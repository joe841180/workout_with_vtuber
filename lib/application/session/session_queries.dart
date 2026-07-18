import '../../domain/segment.dart';
import '../../domain/workout_preset.dart';
import '../../domain/workout_session.dart';
import 'compile_workout_script.dart';

/// Pure read-only queries derived from a compiled workout. These back the UI's
/// progress ring, overall progress bar, "next up" hint and total-duration
/// labels — no new domain logic, just views over `List<Segment>`.

/// Total playing time of a compiled workout.
int totalSeconds(List<Segment> segments) =>
    segments.fold(0, (sum, s) => sum + s.seconds);

/// Total time of a preset, without starting it (list + editor labels).
int presetTotalSeconds(WorkoutPreset preset) =>
    totalSeconds(compileWorkout(preset));

/// Seconds already completed across the whole session: every finished segment
/// plus the elapsed part of the current one.
int elapsedSeconds(WorkoutSession session) {
  var elapsed = 0;
  for (var i = 0; i < session.currentIndex; i++) {
    elapsed += session.segments[i].seconds;
  }
  elapsed += session.current.seconds - session.remainingSeconds;
  return elapsed;
}

/// Seconds left in the whole workout (not just the current segment).
int remainingTotalSeconds(WorkoutSession session) =>
    totalSeconds(session.segments) - elapsedSeconds(session);

/// Progress through the whole workout, 0..1.
double overallProgress(WorkoutSession session) {
  final total = totalSeconds(session.segments);
  if (total <= 0) return 1;
  return (elapsedSeconds(session) / total).clamp(0.0, 1.0);
}

/// Progress through the current segment, 0..1 — drives the countdown ring.
double segmentProgress(WorkoutSession session) {
  final seconds = session.current.seconds;
  if (seconds <= 0) return 1;
  final done = seconds - session.remainingSeconds;
  return (done / seconds).clamp(0.0, 1.0);
}

/// The segment after the current one, or null on the last segment.
Segment? nextSegment(WorkoutSession session) {
  final next = session.currentIndex + 1;
  if (next >= session.segments.length) return null;
  return session.segments[next];
}
