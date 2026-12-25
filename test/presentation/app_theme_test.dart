import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_timer/presentation/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A wrong path fails silently at runtime: the video falls back to a gradient.
  test('every image and video a theme names is bundled', () async {
    for (final theme in themeRegistry) {
      for (final asset in [theme.cardImage, theme.backgroundVideo]) {
        if (asset == null) continue;
        final data = await rootBundle.load(asset);
        expect(data.lengthInBytes, greaterThan(0), reason: asset);
      }
    }
  });
}
