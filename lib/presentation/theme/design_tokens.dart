import 'package:flutter/material.dart';

/// Design tokens shared by every screen.
///
/// Two kinds of surface exist, and the split is deliberate (it is LiquidLens'
/// own rule): **glass** is the floating control layer — toolbars, docks,
/// buttons, the timer disc — and **content** (list rows, form sections) sits on
/// cards underneath it. Glass is never stacked on glass.
class Insets {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class Radii {
  static const card = 24.0;
  static const pane = 28.0;
  static const chip = 999.0;
}

class Motion {
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
}

/// Smallest comfortable touch target.
const double kTouchTarget = 48;

/// Brightness-aware colors for glass and what sits on it.
///
/// LiquidLens recommends a whisper of tint (≤ 0.15), which works over photos.
/// Here list text scrolls underneath the toolbars, so the veil is a bit stronger
/// to keep labels readable; the lensing happens in the rim and stays visible.
class GlassColors {
  const GlassColors._();

  static Color veil(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFF16211F) : Colors.white;

  static double veilOpacity(Brightness brightness) =>
      brightness == Brightness.dark ? 0.42 : 0.50;

  /// Sheets carry sentences and inputs, so they are close to opaque.
  static double sheetOpacity(Brightness brightness) =>
      brightness == Brightness.dark ? 0.78 : 0.82;

  /// Translucent fill and lit hairline of a [ContentCard]. They let the theme's own
  /// backdrop color through, so cards belong to the screen behind them.
  static Color cardFill(Brightness brightness) => Colors.white
      .withValues(alpha: brightness == Brightness.dark ? 0.07 : 0.62);

  static Color cardEdge(Brightness brightness) => Colors.white
      .withValues(alpha: brightness == Brightness.dark ? 0.12 : 0.90);

  /// Quiet fill for controls that sit on a card, such as +/− buttons.
  static Color controlFill(Brightness brightness) =>
      onGlass(brightness).withValues(alpha: 0.10);

  /// Text/icon color that reads on glass and cards for the given brightness.
  static Color onGlass(Brightness brightness) =>
      brightness == Brightness.dark ? Colors.white : const Color(0xFF10262B);

  static Color onGlassMuted(Brightness brightness) =>
      onGlass(brightness).withValues(alpha: 0.70);
}

/// Shared text styles. The timer display uses tabular figures so the countdown
/// doesn't jitter as digits change.
class AppText {
  static const timerDisplay = TextStyle(
    fontSize: 76,
    fontWeight: FontWeight.w700,
    height: 1.0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The number a preset is recognised by: its total time.
  static const presetDuration = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w600,
    height: 1.1,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const stepperValue = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const screenTitle =
      TextStyle(fontSize: 20, fontWeight: FontWeight.w700);

  static const cardTitle = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

  static const fieldLabel =
      TextStyle(fontSize: 16, fontWeight: FontWeight.w500);

  static const sectionTitle =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.6);

  static const meta = TextStyle(
    fontSize: 13,
    fontFeatures: [FontFeature.tabularFigures()],
  );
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
