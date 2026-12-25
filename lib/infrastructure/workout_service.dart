import 'dart:async';
import 'dart:convert';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../application/session/control_scripts.dart';
import '../application/session/tick_script.dart';
import '../domain/segment.dart';
import '../domain/workout_session.dart';
import 'audio_adapter.dart';
import 'sound_pack.dart';

/// Command ids shared between the UI, the notification buttons, and the task
/// handler. Notification button ids MUST match so both routes hit the same
/// control script.
class WorkoutCommand {
  static const pause = 'pause';
  static const skip = 'skip';
  static const previous = 'previous';

  /// Ask the handler to re-send its current session (UI re-attaching).
  static const sync = 'sync';
}

const _sessionDataKey = 'workout_session_json';

/// Encode a session + its effects as the JSON payload sent between isolates.
String _encodePayload(WorkoutSession session, List<WorkoutEffect> effects) {
  return jsonEncode({
    'session': session.toJson(),
    'effects': effects.map((e) => e.name).toList(),
  });
}

/// Entry point for the foreground-service isolate. Must be a top-level function
/// annotated so the AOT compiler keeps it.
@pragma('vm:entry-point')
void startWorkoutCallback() {
  FlutterForegroundTask.setTaskHandler(WorkoutTaskHandler());
}

/// Runs inside the foreground-service isolate. Owns the single source of truth
/// (`_session`), ticks it every second via the pure [tick] script, updates the
/// notification, and streams the session + effects back to the UI. It does NOT
/// play audio: audioplayers needs a ServicesBinding that this background isolate
/// lacks, so beeps are played in the main isolate from the effects we forward.
class WorkoutTaskHandler extends TaskHandler {
  WorkoutSession? _session;

  /// Monotonic clock used to apply exactly one [tick] per real second, no matter
  /// how often (or irregularly) onRepeatEvent fires. Immune to wall-clock jumps.
  final Stopwatch _clock = Stopwatch();
  int _accumMs = 0;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final raw = await FlutterForegroundTask.getData<String>(key: _sessionDataKey);
    if (raw != null) {
      _session = WorkoutSession.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
      _clock.start();
      // The whole workout begins.
      _emit([WorkoutEffect.bigLoopStart]);
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    final current = _session;
    if (current == null) return;

    if (current.status != SessionStatus.running) {
      // Freeze the clock while paused/finished so no time accrues.
      _clock.stop();
      _clock.reset();
      _accumMs = 0;
      return;
    }

    if (!_clock.isRunning) _clock.start();
    _accumMs += _clock.elapsedMilliseconds;
    _clock.reset(); // keeps running, resets elapsed to 0

    // Apply one tick per whole second of real elapsed time.
    var session = current; // non-nullable
    while (_accumMs >= 1000 && session.status == SessionStatus.running) {
      _accumMs -= 1000;
      final result = tick(session);
      session = result.session;
      _session = session;
      _emit(result.effects);
    }
  }

  @override
  void onReceiveData(Object data) => _applyCommand(data);

  @override
  void onNotificationButtonPressed(String id) => _applyCommand(id);

  void _applyCommand(Object data) {
    final session = _session;
    if (session == null || data is! String) return;
    switch (data) {
      case WorkoutCommand.pause:
        _session = pauseResume(session);
        _emit(const []);
        break;
      case WorkoutCommand.skip:
        _session = skipSegment(session);
        _emit(_landingEffects(_session!));
        break;
      case WorkoutCommand.previous:
        _session = previousSegment(session);
        _emit(_landingEffects(_session!));
        break;
      case WorkoutCommand.sync:
        _emit(const []);
        break;
    }
  }

  /// Sound to play after a manual jump lands on a new segment: a small-loop
  /// start when we land on a work interval, the finish sound when we jumped to
  /// the end, otherwise silence.
  List<WorkoutEffect> _landingEffects(WorkoutSession session) {
    if (session.status == SessionStatus.finished) {
      return const [WorkoutEffect.bigLoopEnd];
    }
    if (session.current.type == SegmentType.work) {
      return const [WorkoutEffect.smallLoopStart];
    }
    return const [];
  }

  /// Push the current session (+ effects) to the UI and refresh the notification.
  void _emit(List<WorkoutEffect> effects) {
    final session = _session;
    if (session == null) return;
    FlutterForegroundTask.sendDataToMain(_encodePayload(session, effects));
    unawaited(_updateNotification(session));
  }

  Future<void> _updateNotification(WorkoutSession session) async {
    await FlutterForegroundTask.updateService(
      notificationTitle: notificationTitle(session),
      notificationText: notificationText(session),
      notificationButtons: notificationButtons(session),
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

// --- Notification content helpers (shared by handler and service) ---

String notificationTitle(WorkoutSession s) {
  switch (s.status) {
    case SessionStatus.finished:
      return '完成！';
    case SessionStatus.paused:
      return '已暫停 · ${s.presetName}';
    case SessionStatus.running:
      return s.presetName;
  }
}

String notificationText(WorkoutSession s) {
  if (s.status == SessionStatus.finished) return '所有組數已完成';
  final seg = s.current;
  final time = _fmt(s.remainingSeconds);
  final phase = switch (seg.type) {
    SegmentType.prep => '預備',
    SegmentType.work => '運動 ${seg.label}',
    SegmentType.rest => '休息',
  };
  final setInfo =
      seg.totalSets > 0 ? ' · 第 ${seg.setIndex}/${seg.totalSets} 組' : '';
  return '$phase · $time$setInfo';
}

List<NotificationButton> notificationButtons(WorkoutSession s) {
  if (s.status == SessionStatus.finished) return const [];
  final pauseLabel = s.status == SessionStatus.paused ? '繼續' : '暫停';
  return [
    const NotificationButton(id: WorkoutCommand.previous, text: '上一段'),
    NotificationButton(id: WorkoutCommand.pause, text: pauseLabel),
    const NotificationButton(id: WorkoutCommand.skip, text: '下一段'),
  ];
}

String _fmt(int seconds) {
  final m = (seconds ~/ 60).toString().padLeft(2, '0');
  final sec = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$sec';
}

/// Main-isolate facade over the foreground service. The UI talks only to this.
/// It also owns audio: it plays the beeps forwarded from the service isolate.
class WorkoutService {
  final _controller = StreamController<WorkoutSession?>.broadcast();
  final AudioAdapter _audio = AudioAdapter();
  bool _initialized = false;

  /// Whether a workout is supposed to be on. Payloads already in flight when the
  /// service stops are dropped, so a stopped workout can't reappear in the UI.
  bool _active = false;

  /// The most recent session snapshot, or null when no workout is on. Used to
  /// seed the UI so a screen that subscribes late doesn't flash a spinner.
  WorkoutSession? latest;

  /// Session snapshots pushed from the service isolate; null once stopped.
  Stream<WorkoutSession?> get sessions => _controller.stream;

  void init() {
    if (_initialized) return;
    _initialized = true;
    unawaited(_audio.init());
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'workout_timer',
        channelName: '健身計時',
        channelDescription: '顯示目前運動 / 休息狀態',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        // Fires often; the handler gates to one tick per real second itself.
        eventAction: ForegroundTaskEventAction.repeat(250),
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
    FlutterForegroundTask.addTaskDataCallback(_onData);
    unawaited(_attach());
  }

  /// The service outlives the UI. If the app is reopened mid-workout, pick the
  /// session back up — a paused one never ticks, so it has to be asked for.
  Future<void> _attach() async {
    if (_active || !await FlutterForegroundTask.isRunningService) return;
    _active = true;
    FlutterForegroundTask.sendDataToTask(WorkoutCommand.sync);
  }

  void _onData(Object data) {
    if (data is! String || !_active) return;
    try {
      final map = jsonDecode(data) as Map<String, dynamic>;
      final session =
          WorkoutSession.fromJson(map['session'] as Map<String, dynamic>);
      latest = session;
      _controller.add(session);
      final effects = (map['effects'] as List<dynamic>? ?? [])
          .map((e) => WorkoutEffect.values.byName(e as String))
          .toList();
      if (effects.isNotEmpty) unawaited(_audio.handle(effects));
    } catch (_) {
      // Ignore malformed payloads.
    }
  }

  /// Ask for notification permission (Android 13+). The timer works without it;
  /// only the status-bar controls are missing.
  Future<bool> ensurePermissions() async {
    final perm = await FlutterForegroundTask.checkNotificationPermission();
    if (perm != NotificationPermission.granted) {
      final result =
          await FlutterForegroundTask.requestNotificationPermission();
      return result == NotificationPermission.granted;
    }
    return true;
  }

  Future<void> start(WorkoutSession session) async {
    await FlutterForegroundTask.saveData(
      key: _sessionDataKey,
      value: jsonEncode(session.toJson()),
    );
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
    await FlutterForegroundTask.startService(
      serviceId: 261,
      serviceTypes: const [ForegroundServiceTypes.dataSync],
      notificationTitle: notificationTitle(session),
      notificationText: notificationText(session),
      notificationButtons: notificationButtons(session),
      callback: startWorkoutCallback,
    );
    // Reflect the initial state immediately in the UI.
    _active = true;
    latest = session;
    _controller.add(session);
  }

  /// Switch the sounds used for effects (called when the theme changes).
  Future<void> setSoundPack(SoundPack pack) => _audio.setPack(pack);

  void pause() => FlutterForegroundTask.sendDataToTask(WorkoutCommand.pause);

  void skip() => FlutterForegroundTask.sendDataToTask(WorkoutCommand.skip);

  void previous() =>
      FlutterForegroundTask.sendDataToTask(WorkoutCommand.previous);

  Future<void> stop() async {
    _active = false;
    latest = null;
    _controller.add(null);
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onData);
    unawaited(_audio.dispose());
    _controller.close();
  }
}
