import '../application/session/tick_script.dart';

/// A theme-bound set of sounds. Each field is an audioplayers asset path
/// (relative to `assets/`, e.g. `sounds/beep.wav`). Sounds are chosen by theme,
/// never by individual exercise.
///
/// Until real assets arrive, every theme uses [SoundPack.beeps] — the same
/// placeholder beep for every category (countdown uses a shorter blip).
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

  /// Placeholder pack: plain beeps for every cue.
  const SoundPack.beeps()
      : countdown = 'sounds/countdown.wav',
        bigLoopStart = 'sounds/beep.wav',
        bigLoopEnd = 'sounds/beep.wav',
        smallLoopStart = 'sounds/beep.wav',
        smallLoopEnd = 'sounds/beep.wav';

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
