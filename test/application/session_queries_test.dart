import 'package:flutter_test/flutter_test.dart';
import 'package:workout_timer/application/session/session_queries.dart';
import 'package:workout_timer/application/session/start_workout_script.dart';
import 'package:workout_timer/application/session/tick_script.dart';
import 'package:workout_timer/domain/segment.dart';
import 'package:workout_timer/domain/workout_preset.dart';
import 'package:workout_timer/domain/workout_session.dart';

WorkoutPreset simple({
  int prep = 0,
  int work = 30,
  int rest = 10,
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
  group('presetTotalSeconds', () {
    test('sums work and the rests between sets (no trailing rest)', () {
      // 3 sets: work,rest,work,rest,work = 30*3 + 10*2 = 110
      expect(presetTotalSeconds(simple()), 110);
    });

    test('includes the prep segment', () {
      expect(presetTotalSeconds(simple(prep: 5)), 115);
    });
  });

  group('elapsed / remaining', () {
    test('starts at zero elapsed, full remaining', () {
      final s = startWorkout(simple());
      expect(elapsedSeconds(s), 0);
      expect(remainingTotalSeconds(s), 110);
      expect(overallProgress(s), 0);
    });

    test('counts partial progress through the current segment', () {
      var s = startWorkout(simple());
      s = tick(s).session; // 1s in
      s = tick(s).session; // 2s in
      expect(elapsedSeconds(s), 2);
      expect(remainingTotalSeconds(s), 108);
    });

    test('carries completed segments into elapsed', () {
      var s = startWorkout(simple(work: 2, rest: 3, sets: 2));
      // total = 2 + 3 + 2 = 7
      s = tick(s).session; // work 1 left
      s = tick(s).session; // -> rest (3), work fully done = 2 elapsed
      expect(s.current.type, SegmentType.rest);
      expect(elapsedSeconds(s), 2);
      s = tick(s).session; // rest 2 left -> elapsed 3
      expect(elapsedSeconds(s), 3);
    });

    test('finished session is fully elapsed', () {
      var s = startWorkout(simple(work: 1, rest: 0, sets: 1));
      s = tick(s).session;
      expect(s.status, SessionStatus.finished);
      expect(remainingTotalSeconds(s), 0);
      expect(overallProgress(s), 1);
    });
  });

  group('segmentProgress', () {
    test('is 0 at the start and grows toward 1', () {
      var s = startWorkout(simple(work: 4, sets: 1));
      expect(segmentProgress(s), 0);
      s = tick(s).session; // 3 left of 4
      expect(segmentProgress(s), 0.25);
      s = tick(s).session; // 2 left
      expect(segmentProgress(s), 0.5);
    });
  });

  group('nextSegment', () {
    test('returns the upcoming segment', () {
      final s = startWorkout(simple(work: 30, rest: 10, sets: 2));
      final next = nextSegment(s);
      expect(next, isNotNull);
      expect(next!.type, SegmentType.rest);
      expect(next.seconds, 10);
    });

    test('is null on the last segment', () {
      final s = startWorkout(simple(work: 30, rest: 0, sets: 1));
      expect(nextSegment(s), isNull);
    });
  });
}
