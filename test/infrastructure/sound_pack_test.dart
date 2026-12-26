import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_timer/application/session/tick_script.dart';
import 'package:workout_timer/infrastructure/sound_pack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pack = SoundPack.beeps();

  test('every cue has its own bundled sound', () async {
    expect(pack.assets, hasLength(5));
    for (final asset in pack.assets) {
      final data = await rootBundle.load('assets/$asset');
      expect(data.lengthInBytes, greaterThan(0), reason: asset);
    }
  });

  test('back-to-back work intervals play only the start sound', () {
    expect(
      pack.assetsFor(const [
        WorkoutEffect.smallLoopEnd,
        WorkoutEffect.smallLoopStart,
        WorkoutEffect.updateNotification,
      ]),
      [pack.smallLoopStart],
    );
  });

  test('a work interval followed by rest plays the end sound', () {
    expect(
      pack.assetsFor(const [
        WorkoutEffect.smallLoopEnd,
        WorkoutEffect.updateNotification,
      ]),
      [pack.smallLoopEnd],
    );
  });
}
