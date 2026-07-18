import 'package:flutter/material.dart';

/// Design tokens for the glassmorphism design language. Every screen paints the
/// theme's background gradient and layers translucent "glass" surfaces on top.
///
/// Readability is the main risk of this style, so the glass tint is
/// brightness-aware: dark themes get a faint white veil (light text on top),
/// light themes get a strong white veil (dark text on top).
class Insets {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class Radii {
  static const card = 20.0;
  static const panel = 24.0;
  static const control = 32.0;
  static const chip = 999.0;
}

class Blurs {
  static const subtle = 10.0;
  static const panel = 18.0;
  static const heavy = 28.0;
}

class Motion {
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
}

/// How prominent a glass surface is. Higher levels are more opaque, so they
/// stay readable when stacked on busy backgrounds.
enum GlassLevel { surface, raised, overlay }

/// Brightness-aware glass colors. On light themes the veil is mostly opaque
/// white so `onSurface` (dark) text stays legible; on dark themes it is a thin
/// white film over the gradient.
class GlassColors {
  const GlassColors._();

  static double tintAlpha(Brightness brightness, GlassLevel level) {
    if (brightness == Brightness.dark) {
      switch (level) {
        case GlassLevel.surface:
          return 0.12;
        case GlassLevel.raised:
          return 0.18;
        case GlassLevel.overlay:
          return 0.26;
      }
    }
    switch (level) {
      case GlassLevel.surface:
        return 0.55;
      case GlassLevel.raised:
        return 0.70;
      case GlassLevel.overlay:
        return 0.85;
    }
  }

  static Color tint(Brightness brightness, GlassLevel level) =>
      Colors.white.withValues(alpha: tintAlpha(brightness, level));

  static Color border(Brightness brightness) => Colors.white
      .withValues(alpha: brightness == Brightness.dark ? 0.18 : 0.60);

  /// Text/icon color that reads on top of glass for the given brightness.
  static Color onGlass(Brightness brightness) =>
      brightness == Brightness.dark ? Colors.white : const Color(0xFF10262B);

  static Color onGlassMuted(Brightness brightness) => brightness ==
          Brightness.dark
      ? Colors.white.withValues(alpha: 0.70)
      : const Color(0xFF10262B).withValues(alpha: 0.65);
}

/// Shared text styles. The timer display uses tabular figures so the countdown
/// doesn't jitter as digits change.
class AppText {
  static const timerDisplay = TextStyle(
    fontSize: 96,
    fontWeight: FontWeight.w700,
    height: 1.0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const stepperValue = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const cardTitle = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

  static const sectionTitle =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.6);

  static const meta = TextStyle(fontSize: 13);
}

/// `mm:ss`, or `h:mm:ss` when the workout runs over an hour.
String formatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}
