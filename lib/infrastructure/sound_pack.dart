import '../application/session/tick_script.dart';

/// A theme-bound set of sounds. Each field is an audioplayers asset path
/// (relative to `assets/`, e.g. `sounds/work_start.wav`). Sounds are chosen by theme,
/// never by individual exercise.
///
/// Until real assets arrive, every theme uses [SoundPack.beeps].
class SoundPack {
  final String countdown;
  final String bigLoopStart;
  final String bigLoopEnd;
  final String smallLoopStart;
  final String smallLoopEnd;

  const SoundPack({
    required this.countdown,
    required this.bigLoopStart,
    required this.bigLoopEnd,
    required this.smallLoopStart,
    required this.smallLoopEnd,
  });

  /// Placeholder pack: soft mallet tones. Starts rise in pitch, ends fall.
  const SoundPack.beeps()
      : countdown = 'sounds/countdown.wav',
        bigLoopStart = 'sounds/workout_start.wav',
        bigLoopEnd = 'sounds/workout_end.wav',
        smallLoopStart = 'sounds/work_start.wav',
        smallLoopEnd = 'sounds/work_end.wav';

  /// The asset for a given effect, or null for non-audio effects.
  String? assetFor(WorkoutEffect effect) {
    switch (effect) {
      case WorkoutEffect.countdown:
        return countdown;
      case WorkoutEffect.bigLoopStart:
        return bigLoopStart;
      case WorkoutEffect.bigLoopEnd:
        return bigLoopEnd;
      case WorkoutEffect.smallLoopStart:
        return smallLoopStart;
      case WorkoutEffect.smallLoopEnd:
        return smallLoopEnd;
      case WorkoutEffect.updateNotification:
        return null;
    }
  }

  /// The assets to play for effects emitted together. Back-to-back work
  /// intervals emit an end and a start at once; only the start plays, so the
  /// two don't sound over each other.
  List<String> assetsFor(List<WorkoutEffect> effects) => [
        for (final effect in effects)
          if (effect != WorkoutEffect.smallLoopEnd ||
              !effects.contains(WorkoutEffect.smallLoopStart))
            ?assetFor(effect),
      ];

  /// Distinct asset paths this pack references (for preloading players).
  Set<String> get assets =>
      {countdown, bigLoopStart, bigLoopEnd, smallLoopStart, smallLoopEnd};

  @override
  bool operator ==(Object other) =>
      other is SoundPack &&
      other.countdown == countdown &&
      other.bigLoopStart == bigLoopStart &&
      other.bigLoopEnd == bigLoopEnd &&
      other.smallLoopStart == smallLoopStart &&
      other.smallLoopEnd == smallLoopEnd;

  @override
  int get hashCode => Object.hash(
      countdown, bigLoopStart, bigLoopEnd, smallLoopStart, smallLoopEnd);
}
