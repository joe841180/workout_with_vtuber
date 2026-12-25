import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/control_scripts.dart';
import '../application/session/session_queries.dart';
import '../domain/workout_session.dart';
import 'providers.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass.dart';
import 'theme/glass_background.dart';
import 'theme/glass_sheet.dart';
import 'theme/theme_provider.dart';
import 'widgets/active_session_bar.dart';
import 'widgets/timeline_strip.dart';

/// The screen you stare at mid-workout. Always rendered as a dark, saturated
/// surface (regardless of the app's light/dark theme) so the phase colour reads
/// instantly at arm's length and white text stays legible on it.
///
/// Leaving it (system back or the chevron) does NOT stop the workout — it keeps
/// running and the home screen shows an [ActiveSessionBar] to come back with.
class RunningScreen extends ConsumerStatefulWidget {
  const RunningScreen({super.key});

  @override
  ConsumerState<RunningScreen> createState() => _RunningScreenState();
}

class _RunningScreenState extends ConsumerState<RunningScreen> {
  /// Last session shown, so the screen keeps its content while it slides away
  /// after the workout was stopped.
  WorkoutSession? _last;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(currentThemeProvider);
    final session = _last = ref.watch(activeSessionProvider) ?? _last;
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final phaseColor = theme.phase.forSession(session);
    final finished = session.status == SessionStatus.finished;

    return PopScope(
      // A finished workout has nothing left to come back to: leaving ends it.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && finished) ref.read(workoutServiceProvider).stop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light
            .copyWith(statusBarColor: Colors.transparent),
        // Force a dark surface: glass and text on this screen are always the
        // dark-theme variants, even when the app theme is 淺色.
        child: Theme(
          data: ThemeData(
            brightness: Brightness.dark,
            colorSchemeSeed: theme.seed,
            useMaterial3: true,
            snackBarTheme: appSnackBarTheme,
          ),
          child: GlassBackground(
            allowVideo: theme.immersive,
            phaseColor: theme.immersive ? null : phaseColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // White text has to stay legible over a video's bright areas.
                if (theme.backgroundVideo != null)
                  ColoredBox(color: Colors.black.withValues(alpha: 0.35)),
                // Keep the phase readable through a video/identity gradient.
                if (theme.immersive)
                  AnimatedContainer(
                    duration: Motion.slow,
                    // A video needs to stay visible; a plain gradient doesn't,
                    // and mixing it in only muddies work vs. rest.
                    color: phaseColor.withValues(
                        alpha: theme.backgroundVideo == null ? 0.75 : 0.45),
                  ),
                _RunningView(
                  session: session,
                  phase: theme.phase,
                  phaseColor: phaseColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RunningView extends ConsumerWidget {
  const _RunningView({
    required this.session,
    required this.phase,
    required this.phaseColor,
  });

  final WorkoutSession session;
  final PhaseColors phase;
  final Color phaseColor;

  bool get _finished => session.status == SessionStatus.finished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      // In the bar slot so snackbars float above the controls, not over them.
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
            Insets.lg, 0, Insets.lg, Insets.xl),
        child: _finished ? _finishedActions(context, ref) : _controls(ref),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topBar(context, ref),
            Expanded(
              child: Center(child: _finished ? _summary() : _disc()),
            ),
            if (!_finished) _nextUp(),
            const SizedBox(height: Insets.lg),
          ],
        ),
      ),
    );
  }

  static final _soft = Colors.white.withValues(alpha: 0.85);

  /// Minimise, preset name, stop; then whole-workout progress.
  Widget _topBar(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          Insets.lg, Insets.sm, Insets.lg, 0),
      child: Column(
        children: [
          Row(
            children: [
              if (_finished)
                const SizedBox(width: kTouchTarget, height: kTouchTarget)
              else
                GlassIconButton(
                  icon: Icons.keyboard_arrow_down,
                  tooltip: '縮小，繼續計時',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
                  child: Text(
                    session.presetName,
                    style: AppText.cardTitle.copyWith(color: Colors.white),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (_finished)
                const SizedBox(width: kTouchTarget, height: kTouchTarget)
              else
                GlassIconButton(
                  icon: Icons.close,
                  tooltip: '結束運動',
                  onPressed: () => _confirmStop(context, ref),
                ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.chip),
            child: LinearProgressIndicator(
              value: overallProgress(session),
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: Insets.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('已過 ${formatDuration(elapsedSeconds(session))}',
                  style: AppText.meta.copyWith(color: _soft)),
              Text('剩餘 ${formatDuration(remainingTotalSeconds(session))}',
                  style: AppText.meta.copyWith(color: _soft)),
            ],
          ),
        ],
      ),
    );
  }

  /// The lens: a glass disc with the countdown ring and the time.
  Widget _disc() {
    final seg = session.current;
    final paused = session.status == SessionStatus.paused;
    return LayoutBuilder(builder: (context, box) {
      final side = math.min(
          312.0, math.min(box.maxWidth - Insets.xxl * 2, box.maxHeight));
      return SizedBox.square(
        dimension: side,
        child: Glass(
          radius: side / 2,
          bezel: 34,
          refraction: 34,
          blur: 1.5,
          tint: Colors.white,
          tintOpacity: 0.08,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(Insets.xl),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: segmentProgress(session)),
                    duration: Motion.base,
                    builder: (context, progress, _) => CustomPaint(
                      painter: _RingPainter(
                        progress: progress,
                        color: Colors.white,
                        track: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(44),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 200),
                        child: Text(
                          paused
                              ? '已暫停 · ${phaseLabel(session, seg)}'
                              : phaseLabel(session, seg),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: Insets.xs),
                      Text(
                        formatDuration(session.remainingSeconds),
                        style:
                            AppText.timerDisplay.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: Insets.xs),
                      // Always takes its line, so the time doesn't shift between
                      // prep and the first set.
                      Text(
                        seg.totalSets > 0
                            ? '第 ${seg.setIndex} / ${seg.totalSets} 組'
                            : '準備開始',
                        style: TextStyle(color: _soft, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _summary() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle, color: Colors.white, size: 88),
          const SizedBox(height: Insets.lg),
          const Text('完成！',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: Insets.sm),
          Text(
            '總時長 ${formatDuration(totalSeconds(session.segments))}',
            style: TextStyle(color: _soft, fontSize: 16),
          ),
          const SizedBox(height: Insets.xl),
          SizedBox(
            width: 240,
            child: TimelineStrip(segments: session.segments, phase: phase),
          ),
        ],
      );

  /// "下一個 · 休息 10s" so you know what's coming without doing the maths.
  Widget _nextUp() {
    final next = nextSegment(session);
    return Text(
      next == null
          ? '最後一段，撐住！'
          : '下一個 · ${phaseLabel(session, next)} ${next.seconds}s',
      style: const TextStyle(color: Colors.white, fontSize: 18),
      overflow: TextOverflow.ellipsis,
    );
  }

  /// One glass capsule; the buttons inside are plain so glass isn't stacked.
  Widget _controls(WidgetRef ref) {
    final service = ref.read(workoutServiceProvider);
    final paused = session.status == SessionStatus.paused;
    return Glass(
      radius: 56,
      tint: Colors.white,
      tintOpacity: 0.12,
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _sideButton(Icons.skip_previous, '上一段', service.previous),
          Tooltip(
            message: paused ? '繼續' : '暫停',
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  service.pause();
                },
                child: SizedBox.square(
                  dimension: 96,
                  child: Icon(
                    paused ? Icons.play_arrow : Icons.pause,
                    color: phaseColor,
                    size: 56,
                  ),
                ),
              ),
            ),
          ),
          _sideButton(Icons.skip_next, '下一段', service.skip),
        ],
      ),
    );
  }

  Widget _sideButton(IconData icon, String label, VoidCallback onTap) =>
      InkResponse(
        radius: 48,
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        child: SizedBox.square(
          dimension: 80,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 38),
              Text(label, style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );

  Widget _finishedActions(BuildContext context, WidgetRef ref) => SheetActions(
        cancelLabel: '再做一次',
        confirmLabel: '完成',
        onCancel: () => ref
            .read(workoutServiceProvider)
            .start(restartSession(session)),
        // Popping a finished workout also stops the service (see PopScope).
        onConfirm: () => Navigator.of(context).pop(),
      );

  Future<void> _confirmStop(BuildContext context, WidgetRef ref) async {
    final service = ref.read(workoutServiceProvider);
    final navigator = Navigator.of(context);
    final stop = await confirmSheet(
      context,
      title: '結束這次運動？',
      message: '進度不會保留。只想離開這個畫面的話，按左上角縮小即可，計時會繼續。',
      cancelLabel: '繼續運動',
      confirmLabel: '結束',
    );
    if (!stop) return;
    await service.stop();
    if (context.mounted) navigator.pop();
  }
}

/// Draws the countdown ring: a full faint track plus a progress arc starting at
/// 12 o'clock.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  static const stroke = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
