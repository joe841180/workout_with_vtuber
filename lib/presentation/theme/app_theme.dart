import 'package:flutter/material.dart';

import '../../infrastructure/sound_pack.dart';

/// Background colors for each timer phase (used by the running screen).
class PhaseColors {
  final Color prep;
  final Color work;
  final Color rest;
  final Color finished;

  const PhaseColors({
    required this.prep,
    required this.work,
    required this.rest,
    required this.finished,
  });

  static const teal = PhaseColors(
    prep: Color(0xFF3949AB), // indigo 600
    work: Color(0xFF00897B), // teal 600
    rest: Color(0xFFF4511E), // deepOrange 600
    finished: Color(0xFF455A64), // blueGrey 700
  );
}

/// A selectable app theme. Bundles the Material color scheme, the running-screen
/// phase colors, the [SoundPack], and optional immersive media (card image +
/// background video). VTuber themes ship [locked] until their assets arrive.
class AppThemeDef {
  final String id;
  final String name;
  final Brightness brightness;
  final Color seed;
  final PhaseColors phase;
  final SoundPack sounds;

  /// Two-stop gradient used for the picker card and (when [immersive]) the
  /// running-screen background where no video is set. This is the theme's
  /// "identity" gradient — saturated and representative.
  final List<Color> gradient;

  /// Two-stop gradient painted behind every screen, for glass to blur against.
  /// Kept separate from [gradient] so light themes stay genuinely light instead
  /// of turning the whole app into a saturated slab. Falls back to [gradient].
  final List<Color>? backgroundGradientOverride;

  /// Optional still image for the picker card (null → gradient is used).
  final String? cardImage;

  /// Optional looping background video for the running screen (null → gradient
  /// or solid phase color).
  final String? backgroundVideo;

  /// When true, the running screen uses a rich background (video/gradient) with
  /// frosted-glass info panels. Base light/dark keep the clean solid look.
  final bool immersive;

  /// VTuber placeholders: shown in the picker but not selectable yet.
  final bool locked;

  /// Section heading in the theme picker.
  final String category;

  const AppThemeDef({
    required this.id,
    required this.name,
    required this.brightness,
    required this.seed,
    required this.sounds,
    required this.gradient,
    this.backgroundGradientOverride,
    this.phase = PhaseColors.teal,
    this.cardImage,
    this.backgroundVideo,
    this.immersive = false,
    this.locked = false,
    this.category = '基本',
  });

  /// The gradient painted behind every screen.
  List<Color> get backgroundGradient => backgroundGradientOverride ?? gradient;

  ThemeData toThemeData() => ThemeData(
        colorSchemeSeed: seed,
        brightness: brightness,
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.transparent,
      );
}

/// All themes shown in the picker, in display order.
const List<AppThemeDef> themeRegistry = [
  AppThemeDef(
    id: 'light',
    name: '淺色',
    brightness: Brightness.light,
    seed: Colors.teal,
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFF4DB6AC), Color(0xFF00897B)],
    // Light, low-saturation backdrop so white glass + dark text stays readable.
    backgroundGradientOverride: [Color(0xFFE0F2F1), Color(0xFFB2DFDB)],
  ),
  AppThemeDef(
    id: 'dark',
    name: '深色',
    brightness: Brightness.dark,
    seed: Colors.teal,
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFF00695C), Color(0xFF102027)],
    backgroundGradientOverride: [Color(0xFF0B1F1C), Color(0xFF102027)],
  ),
  // Demo theme to exercise the immersive background + frosted glass now, before
  // any VTuber video assets exist. Safe to remove or repurpose later.
  AppThemeDef(
    id: 'demo_glass',
    name: '示範(毛玻璃)',
    brightness: Brightness.dark,
    seed: Color(0xFF7E57C2),
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFF7E57C2), Color(0xFFEC407A)],
    phase: PhaseColors(
      prep: Color(0xFF5E35B1),
      work: Color(0xFF00897B),
      rest: Color(0xFFEC407A),
      finished: Color(0xFF37474F),
    ),
    immersive: true,
  ),
  // --- VTuber placeholders (locked until assets provided) ---
  AppThemeDef(
    id: 'vtuber_a',
    name: 'VTuber A（即將推出）',
    brightness: Brightness.dark,
    seed: Color(0xFF29B6F6),
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFF29B6F6), Color(0xFF1565C0)],
    immersive: true,
    locked: true,
    category: 'VTuber',
  ),
  AppThemeDef(
    id: 'vtuber_b',
    name: 'VTuber B（即將推出）',
    brightness: Brightness.dark,
    seed: Color(0xFFEF5350),
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFFFF7043), Color(0xFFC62828)],
    immersive: true,
    locked: true,
    category: 'VTuber',
  ),
  AppThemeDef(
    id: 'vtuber_c',
    name: 'VTuber C（即將推出）',
    brightness: Brightness.dark,
    seed: Color(0xFF66BB6A),
    sounds: SoundPack.beeps(),
    gradient: [Color(0xFF9CCC65), Color(0xFF2E7D32)],
    immersive: true,
    locked: true,
    category: 'VTuber',
  ),
];

const String kDefaultThemeIdLight = 'light';
const String kDefaultThemeIdDark = 'dark';

AppThemeDef themeById(String id) =>
    themeRegistry.firstWhere((t) => t.id == id, orElse: () => themeRegistry[0]);
