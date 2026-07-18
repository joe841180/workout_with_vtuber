import '../../domain/workout_preset.dart';
import '../../domain/workout_session.dart';
import 'compile_workout_script.dart';

/// Transaction Script: build a fresh running session from a preset. Pure.
///
/// Throws [ArgumentError] if the preset compiles to no playable segments.
WorkoutSession startWorkout(WorkoutPreset preset) {
  final segments = compileWorkout(preset);
  if (segments.isEmpty) {
    throw ArgumentError('Preset "${preset.name}" has no segments to play.');
  }
  return WorkoutSession(
    presetId: preset.id,
    presetName: preset.name,
    segments: segments,
    currentIndex: 0,
    remainingSeconds: segments.first.seconds,
    status: SessionStatus.running,
  );
}
