import 'dart:ui';

import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// A frosted-glass surface: blurs what is behind it and lays a translucent veil
/// on top. The veil strength adapts to the theme brightness (see [GlassColors]),
/// which is what keeps text readable on light themes.
///
/// PERFORMANCE: [BackdropFilter] is expensive. Use this for a bounded number of
/// panels per screen. For repeated items in a scrolling list use [GlassSurface],
/// which fakes the look with a translucent fill and no blur.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.level = GlassLevel.raised,
    this.blur = Blurs.panel,
    this.borderRadius = Radii.panel,
    this.padding = const EdgeInsets.all(Insets.xl),
    this.onTap,
  });

  final Widget child;
  final GlassLevel level;
  final double blur;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: _GlassSkin(
          brightness: brightness,
          level: level,
          radius: radius,
          padding: padding,
          onTap: onTap,
          child: child,
        ),
      ),
    );
  }
}

/// Same visual language as [GlassPanel] but WITHOUT a BackdropFilter — a
/// translucent fill only. Cheap enough to use for every row of a long list.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.level = GlassLevel.surface,
    this.borderRadius = Radii.card,
    this.padding = const EdgeInsets.all(Insets.lg),
    this.onTap,
  });

  final Widget child;
  final GlassLevel level;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return _GlassSkin(
      brightness: brightness,
      level: level,
      radius: BorderRadius.circular(borderRadius),
      padding: padding,
      onTap: onTap,
      child: child,
    );
  }
}

/// Shared fill + border + optional ink, so blurred and non-blurred glass look
/// identical apart from the blur.
class _GlassSkin extends StatelessWidget {
  const _GlassSkin({
    required this.brightness,
    required this.level,
    required this.radius,
    required this.padding,
    required this.child,
    this.onTap,
  });

  final Brightness brightness;
  final GlassLevel level;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GlassColors.tint(brightness, level),
        borderRadius: radius,
        border: Border.all(color: GlassColors.border(brightness)),
      ),
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: content,
              ),
            ),
    );
  }
}
