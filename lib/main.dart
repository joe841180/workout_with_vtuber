import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'application/preset/default_presets.dart';
import 'infrastructure/preset_repository_impl.dart';
import 'presentation/preset_list_screen.dart';
import 'presentation/providers.dart';
import 'presentation/theme/theme_provider.dart';
import 'third_party/liquid_lens/liquid_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await LiquidGlassRefractive.load();
  } catch (e) {
    // Glass degrades to blur-only panes; never block startup on a shader.
    debugPrint('LiquidLens shader unavailable: $e');
  }
  final prefs = await SharedPreferences.getInstance();
  await SharedPrefsPresetRepository(prefs)
      .seedIfNeverInitialized(defaultPresets());
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  @override
  void initState() {
    super.initState();
    // Apply the selected theme's sounds to the audio adapter at startup.
    final theme = ref.read(currentThemeProvider);
    ref.read(workoutServiceProvider).setSoundPack(theme.sounds);
  }

  @override
  Widget build(BuildContext context) {
    // Keep sounds in sync whenever the theme changes.
    ref.listen(currentThemeProvider, (_, next) {
      ref.read(workoutServiceProvider).setSoundPack(next.sounds);
    });
    final theme = ref.watch(currentThemeProvider);
    return MaterialApp(
      title: '健身計時',
      debugShowCheckedModeBanner: false,
      theme: theme.toThemeData(),
      home: const PresetListScreen(),
    );
  }
}
