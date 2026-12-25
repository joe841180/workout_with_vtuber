import 'package:flutter/material.dart';

import '../../third_party/liquid_lens/liquid_glass.dart';
import 'design_tokens.dart';

/// The app's one glass material: a LiquidLens refractive pane with this app's
/// legibility veil. Everything glassy on screen goes through here.
///
/// Use it only for floating controls, a handful per screen — each pane costs a
/// backdrop pass. Content belongs on a [ContentCard].
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = Radii.pane,
    this.padding = EdgeInsets.zero,
    this.tint,
    this.tintOpacity,
    this.bezel = 20,
    this.refraction = 18,
    this.blur = 5,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final double? tintOpacity;
  final double bezel;
  final double refraction;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final color = tint ?? GlassColors.veil(brightness);
    final content = Material(type: MaterialType.transparency, child: child);

    // Same contract as LiquidLens on the web: people who ask the system for more
    // contrast get a solid surface instead of a see-through one.
    if (MediaQuery.highContrastOf(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
              color.withValues(alpha: 0.9), Theme.of(context).colorScheme.surface),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: GlassColors.onGlassMuted(brightness)),
        ),
        child: Padding(padding: padding, child: content),
      );
    }

    return LiquidGlassRefractive(
      borderRadius: radius,
      bezel: bezel,
      refraction: refraction,
      blur: blur,
      tint: color,
      tintOpacity: tintOpacity ?? GlassColors.veilOpacity(brightness),
      padding: padding,
      child: content,
    );
  }
}

/// Round glass button for a single icon.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Glass(
      radius: kTouchTarget / 2,
      child: IconButton(
        constraints: const BoxConstraints.tightFor(
            width: kTouchTarget, height: kTouchTarget),
        icon: Icon(icon),
        color: GlassColors.onGlass(Theme.of(context).brightness),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

/// Glass capsule tinted with the theme's primary color — the one prominent
/// action on a screen. Lights up and gives slightly when pressed.
class GlassActionButton extends StatefulWidget {
  const GlassActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<GlassActionButton> createState() => _GlassActionButtonState();
}

class _GlassActionButtonState extends State<GlassActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1,
      duration: Motion.fast,
      child: Glass(
        radius: 28,
        tint: scheme.primary,
        tintOpacity: 0.86,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: widget.onPressed,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, color: scheme.onPrimary),
                  const SizedBox(width: Insets.sm),
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opaque surface for content: list rows and form sections. Not glass — glass
/// floats above these.
class ContentCard extends StatelessWidget {
  const ContentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Insets.lg),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: GlassColors.card(Theme.of(context).colorScheme),
      borderRadius: BorderRadius.circular(Radii.card),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
