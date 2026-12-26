import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workout_timer/application/session/control_scripts.dart';
import 'package:workout_timer/domain/workout_preset.dart';
import 'package:workout_timer/domain/workout_session.dart';
import 'package:workout_timer/infrastructure/preset_repository_impl.dart';
import 'package:workout_timer/infrastructure/sound_pack.dart';
import 'package:workout_timer/infrastructure/workout_service.dart';
import 'package:workout_timer/main.dart';
import 'package:workout_timer/presentation/providers.dart';
import 'package:workout_timer/presentation/running_screen.dart';
import 'package:workout_timer/presentation/widgets/active_session_bar.dart';

/// The service facade without the plugin: applies the same pure scripts.
class FakeWorkoutService implements WorkoutService {
  final _controller = StreamController<WorkoutSession?>.broadcast();
  bool notificationsAllowed = true;

  @override
  WorkoutSession? latest;

  void push(WorkoutSession? session) {
    latest = session;
    _controller.add(session);
  }

  @override
  Stream<WorkoutSession?> get sessions => _controller.stream;
  @override
  void init() {}
  @override
  Future<bool> ensurePermissions() async => notificationsAllowed;
  @override
  Future<void> start(WorkoutSession session) async => push(session);
  @override
  Future<void> stop() async => push(null);
  @override
  void pause() => push(pauseResume(latest!));
  @override
  void skip() => push(skipSegment(latest!));
  @override
  void previous() => push(previousSegment(latest!));
  @override
  Future<void> setSoundPack(SoundPack pack) async {}
  @override
  void dispose() => _controller.close();
}

WorkoutPreset preset(String id, String name) => WorkoutPreset(
      id: id,
      name: name,
      mode: WorkoutMode.simple,
      prepSeconds: 0,
      workSeconds: 20,
      restSeconds: 10,
      sets: 2,
    );

void main() {
  late FakeWorkoutService service;
  late SharedPreferences prefs;

  Future<void> launch(WidgetTester tester,
      {List<WorkoutPreset>? presets}) async {
    tester.view.physicalSize = const Size(1080, 2424);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await SharedPrefsPresetRepository(prefs)
        .saveAll(presets ?? [preset('a', '腹肌'), preset('b', '深蹲')]);
    service = FakeWorkoutService();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        workoutServiceProvider.overrideWithValue(service),
      ],
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
  }

  Future<List<String>> storedNames() async =>
      (await SharedPrefsPresetRepository(prefs).loadAll())
          .map((p) => p.name)
          .toList();

  testWidgets('leaving a running workout keeps it reachable from home',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('開始 腹肌'));
    await tester.pumpAndSettle();
    expect(find.byType(RunningScreen), findsOneWidget);

    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    expect(service.latest?.status, SessionStatus.running);
    expect(find.byType(ActiveSessionBar), findsOneWidget);

    await tester.tap(find.byType(ActiveSessionBar));
    await tester.pumpAndSettle();
    expect(find.byType(RunningScreen), findsOneWidget);
  });

  testWidgets('starting another workout asks before replacing', (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('開始 腹肌'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('開始 深蹲'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(service.latest?.presetName, '腹肌');

    await tester.tap(find.byTooltip('開始 深蹲'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('結束並開始'));
    await tester.pumpAndSettle();
    expect(service.latest?.presetName, '深蹲');
    expect(find.byType(RunningScreen), findsOneWidget);
  });

  testWidgets('stopping confirms, then returns home with no active bar',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('開始 腹肌'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('結束運動'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('結束'));
    await tester.pumpAndSettle();
    expect(find.byType(RunningScreen), findsNothing);
    expect(find.byType(ActiveSessionBar), findsNothing);
    expect(service.latest, isNull);
  });

  testWidgets('a finished workout can be repeated; leaving it ends it',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('開始 腹肌'));
    await tester.pumpAndSettle();
    while (service.latest!.status != SessionStatus.finished) {
      service.skip();
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('再做一次'));
    await tester.pumpAndSettle();
    expect(service.latest?.status, SessionStatus.running);
    expect(service.latest?.currentIndex, 0);

    while (service.latest!.status != SessionStatus.finished) {
      service.skip();
    }
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(service.latest, isNull);
  });

  testWidgets('a denied notification permission does not block the workout',
      (tester) async {
    await launch(tester);
    service.notificationsAllowed = false;
    await tester.tap(find.byTooltip('開始 腹肌'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RunningScreen), findsOneWidget);
    expect(find.textContaining('未開啟通知權限'), findsWidgets);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('delete can be undone, back at the same position',
      (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('更多').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('刪除'));
    await tester.pumpAndSettle();
    expect(await storedNames(), ['深蹲']);

    await tester.tap(find.text('復原'));
    await tester.pumpAndSettle();
    expect(await storedNames(), ['腹肌', '深蹲']);
  });

  testWidgets('home fits a long name and many sets at double text size',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(tester, presets: [
      preset('a', '星期三晚上下班後的超長核心與下肢綜合訓練菜單').copyWith(sets: 200),
    ]);
    // An overflow would already have failed the test.
    expect(find.text('1:39:50'), findsOneWidget);
  });

  testWidgets('editor and theme page fit double text size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(tester);
    await tester.tap(find.text('腹肌'));
    await tester.pumpAndSettle();
    expect(find.text('開始前預備倒數'), findsOneWidget);
    await tester.tap(find.text('循環'));
    await tester.pumpAndSettle();
    expect(find.text('動作名稱'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('放棄'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('主題'));
    await tester.pumpAndSettle();
    expect(find.text('使用中'), findsOneWidget);
  });

  testWidgets('circuit number labels stay on one line on a 384dp wide phone',
      (tester) async {
    await launch(tester);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.8125;
    await tester.tap(find.text('新增設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('循環'));
    await tester.pumpAndSettle();

    for (final label in ['循環重複次數', '開始前預備倒數']) {
      final text = find.textContaining(label);
      await tester.scrollUntilVisible(text, 200,
          scrollable: find.byType(Scrollable).first);
      expect(tester.getSize(text).height, lessThan(16 * 2), reason: label);
    }
  });

  testWidgets('an empty list points to creating a preset', (tester) async {
    await launch(tester, presets: []);
    expect(find.text('還沒有任何設定'), findsOneWidget);
    expect(find.text('新增設定'), findsOneWidget);
  });

  testWidgets('a new preset can be saved without typing a name',
      (tester) async {
    await launch(tester);
    await tester.tap(find.text('新增設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('儲存'));
    await tester.pumpAndSettle();
    expect(await storedNames(), ['腹肌', '深蹲', '運動 30s × 8 組']);
  });

  testWidgets('the editor only asks before leaving when something changed',
      (tester) async {
    await launch(tester);
    await tester.tap(find.text('腹肌'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('編輯設定'), findsNothing);

    await tester.tap(find.text('腹肌'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('放棄這次的修改？'), findsOneWidget);
    await tester.tap(find.text('放棄'));
    await tester.pumpAndSettle();
    expect(find.text('編輯設定'), findsNothing);
  });
}
