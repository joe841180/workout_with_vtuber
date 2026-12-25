import 'package:flutter_test/flutter_test.dart';
import 'package:workout_timer/application/session/compile_workout_script.dart';
import 'package:workout_timer/application/session/control_scripts.dart';
import 'package:workout_timer/application/session/start_workout_script.dart';
import 'package:workout_timer/application/session/tick_script.dart';
import 'package:workout_timer/domain/interval_block.dart';
import 'package:workout_timer/domain/segment.dart';
import 'package:workout_timer/domain/workout_preset.dart';
import 'package:workout_timer/domain/workout_session.dart';

WorkoutPreset simple({
  int prep = 0,
  int work = 30,
  int rest = 15,
  int sets = 3,
}) =>
    WorkoutPreset(
      id: 's',
      name: '深蹲',
      mode: WorkoutMode.simple,
      prepSeconds: prep,
      workSeconds: work,
      restSeconds: rest,
      sets: sets,
    );

void main() {
  group('compileWorkout - simple', () {
    test('flattens sets with rest between but not after the last', () {
      final segs = compileWorkout(simple(prep: 0, sets: 3));
      // work, rest, work, rest, work  => 5 segments, no trailing rest
      expect(segs.map((s) => s.type).toList(), [
        SegmentType.work,
        SegmentType.rest,
        SegmentType.work,
        SegmentType.rest,
        SegmentType.work,
      ]);
      expect(segs.last.type, SegmentType.work);
      expect(segs.first.setIndex, 1);
      expect(segs[2].setIndex, 2);
    });

    test('prepends a prep segment when prepSeconds > 0', () {
      final segs = compileWorkout(simple(prep: 5, sets: 1));
      expect(segs.first.type, SegmentType.prep);
      expect(segs.first.seconds, 5);
      expect(segs.length, 2); // prep + single work, no rest
    });

    test('rest of 0 is skipped', () {
      final segs = compileWorkout(simple(rest: 0, sets: 2));
      expect(segs.every((s) => s.type != SegmentType.rest), isTrue);
    });
  });

  group('compileWorkout - circuit', () {
    final circuit = WorkoutPreset(
      id: 'c',
      name: '循環',
      mode: WorkoutMode.circuit,
      prepSeconds: 0,
      repeat: 2,
      blocks: const [
        IntervalBlock(name: '深蹲', workSeconds: 40, restSeconds: 20),
        IntervalBlock(name: '棒式', workSeconds: 60, restSeconds: 20),
      ],
    );

    test('repeats blocks and drops trailing rest', () {
      final segs = compileWorkout(circuit);
      // (work,rest,work,rest) x2 = 8, minus trailing rest = 7
      expect(segs.length, 7);
      expect(segs.last.type, SegmentType.work);
      expect(segs.last.label, '棒式');
      expect(segs.first.label, '深蹲');
      expect(segs.first.seconds, 40);
    });
  });

  group('startWorkout', () {
    test('starts at first segment, running', () {
      final s = startWorkout(simple(prep: 5));
      expect(s.currentIndex, 0);
      expect(s.status, SessionStatus.running);
      expect(s.remainingSeconds, 5);
      expect(s.current.type, SegmentType.prep);
    });

    test('throws when preset has no segments', () {
      final empty = WorkoutPreset(
          id: 'x', name: 'x', mode: WorkoutMode.simple, prepSeconds: 0, sets: 0);
      expect(() => startWorkout(empty), throwsArgumentError);
    });
  });

  group('tick', () {
    test('counts down within a segment (no countdown beep above 5s)', () {
      final s = startWorkout(simple(work: 10, sets: 1));
      final r = tick(s);
      expect(r.session.remainingSeconds, 9);
      expect(r.effects, contains(WorkoutEffect.updateNotification));
      expect(r.effects, isNot(contains(WorkoutEffect.countdown)));
    });

    test('emits countdown in the last 5 seconds but not at 6', () {
      var s = startWorkout(simple(work: 7, sets: 1));
      final r6 = tick(s); // 6
      expect(r6.session.remainingSeconds, 6);
      expect(r6.effects, isNot(contains(WorkoutEffect.countdown)));
      final r5 = tick(r6.session); // 5
      expect(r5.session.remainingSeconds, 5);
      expect(r5.effects, contains(WorkoutEffect.countdown));
    });

    test('work -> rest emits smallLoopEnd (not start)', () {
      var s = startWorkout(simple(work: 2, rest: 5, sets: 2));
      s = tick(s).session; // 1
      final r = tick(s); // -> next (rest)
      expect(r.session.currentIndex, 1);
      expect(r.session.current.type, SegmentType.rest);
      expect(r.effects, contains(WorkoutEffect.smallLoopEnd));
      expect(r.effects, isNot(contains(WorkoutEffect.smallLoopStart)));
    });

    test('rest -> work emits smallLoopStart (not end)', () {
      var s = startWorkout(simple(work: 3, rest: 1, sets: 2));
      s = tick(s).session; // work 2
      s = tick(s).session; // work 1
      s = tick(s).session; // -> rest (index1), remaining 1
      expect(s.current.type, SegmentType.rest);
      final r = tick(s); // rest ends -> work set2
      expect(r.session.current.type, SegmentType.work);
      expect(r.effects, contains(WorkoutEffect.smallLoopStart));
      expect(r.effects, isNot(contains(WorkoutEffect.smallLoopEnd)));
    });

    test('finishes after the last segment with bigLoopEnd', () {
      var s = startWorkout(simple(work: 1, sets: 1));
      final r = tick(s);
      expect(r.session.status, SessionStatus.finished);
      expect(r.effects, contains(WorkoutEffect.bigLoopEnd));
    });

    test('work -> work (no rest) emits both smallLoopEnd and smallLoopStart', () {
      var s = startWorkout(simple(work: 1, rest: 0, sets: 2));
      final r = tick(s); // work set1 ends -> work set2
      expect(r.session.current.type, SegmentType.work);
      expect(r.effects, contains(WorkoutEffect.smallLoopEnd));
      expect(r.effects, contains(WorkoutEffect.smallLoopStart));
    });

    test('paused session does not advance', () {
      final s =
          startWorkout(simple(work: 10, sets: 1)).copyWith(status: SessionStatus.paused);
      final r = tick(s);
      expect(r.session.remainingSeconds, 10);
      expect(r.effects, isEmpty);
    });
  });

  group('control scripts', () {
    test('restartSession replays a finished workout from the top', () {
      final start = startWorkout(simple(prep: 5));
      final done = start.copyWith(
        currentIndex: start.segments.length - 1,
        remainingSeconds: 0,
        status: SessionStatus.finished,
      );
      final again = restartSession(done);
      expect(again.currentIndex, 0);
      expect(again.remainingSeconds, 5);
      expect(again.status, SessionStatus.running);
      expect(again.segments, done.segments);
    });

    test('pauseResume toggles status', () {
      final running = startWorkout(simple());
      final paused = pauseResume(running);
      expect(paused.status, SessionStatus.paused);
      expect(pauseResume(paused).status, SessionStatus.running);
    });

    test('skipSegment jumps to next segment start', () {
      final s = startWorkout(simple(work: 30, rest: 15, sets: 2));
      final skipped = skipSegment(s);
      expect(skipped.currentIndex, 1);
      expect(skipped.remainingSeconds, 15);
    });

    test('skip on last segment finishes', () {
      final s = startWorkout(simple(work: 30, sets: 1));
      expect(skipSegment(s).status, SessionStatus.finished);
    });

    test('previous restarts current segment when >1s elapsed', () {
      var s = startWorkout(simple(work: 30, rest: 15, sets: 2));
      s = skipSegment(s); // now on rest, remaining 15
      s = s.copyWith(remainingSeconds: 10); // 5s elapsed
      final prev = previousSegment(s);
      expect(prev.currentIndex, 1); // stays, restarts
      expect(prev.remainingSeconds, 15);
    });

    test('previous goes to prior segment when near the start', () {
      var s = startWorkout(simple(work: 30, rest: 15, sets: 2));
      s = skipSegment(s); // on rest index1, remaining 15 (0s elapsed)
      final prev = previousSegment(s);
      expect(prev.currentIndex, 0);
      expect(prev.remainingSeconds, 30);
    });
  });
}
