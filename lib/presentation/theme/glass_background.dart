import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design_tokens.dart';
import 'glass.dart';
import 'theme_provider.dart';
import 'video_background.dart';

/// Paints the backdrop behind [child]: the theme's gradient plus a few large
/// discs. The discs are not decoration for its own sake — glass can only show
/// its lensing when there are edges behind it to bend, and a bare gradient has
/// none.
///
/// Pass [phaseColor] when a screen wants its own backdrop (the running screen
/// uses the phase color so work/rest stays recognisable at a glance).
/// Immersive themes with a video play it instead, unless overridden.
class GlassBackground extends ConsumerWidget {
  const GlassBackground({
    super.key,
    required this.child,
    this.phaseColor,
    this.allowVideo = false,
    this.softGlow = false,
  });

  final Widget child;
  final Color? phaseColor;

  /// Only the running screen opts into the theme's background video.
  final bool allowVideo;

  /// Melts the discs into glows, for screens whose cards let the backdrop
  /// through (a hard edge would cut across their text).
  final bool softGlow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(currentThemeProvider);
    final phase = phaseColor;

    final Widget backdrop;
    if (phase != null) {
      // Cross-fade between phases instead of snapping.
      backdrop = TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: phase),
        duration: Motion.slow,
        builder: (context, color, _) => _Backdrop(
          gradient: phaseGradient(color ?? phase),
          discs: [
            Colors.white.withValues(alpha: 0.16),
            Colors.black.withValues(alpha: 0.20),
          ],
        ),
      );
    } else {
      final still = _Backdrop(
        gradient: theme.backgroundGradient,
        discs: [
          theme.gradient.first.withValues(alpha: 0.32),
          theme.gradient.last.withValues(alpha: 0.24),
        ],
        soft: softGlow,
      );
      backdrop = allowVideo && theme.backgroundVideo != null
          ? VideoBackground(asset: theme.backgroundVideo!, fallback: still)
          : still;
    }

    return Stack(fit: StackFit.expand, children: [backdrop, child]);
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.gradient,
    required this.discs,
    this.soft = false,
  });

  final List<Color> gradient;
  final List<Color> discs;
  final bool soft;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _BackdropPainter(gradient, discs, soft),
        ),
      );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.gradient, this.discs, this.soft);

  final List<Color> gradient;
  final List<Color> discs;
  final bool soft;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    final w = size.width, h = size.height;
    // Placed so an edge passes behind the toolbar, the timer disc and the dock.
    _disc(canvas, Offset(w * 0.92, h * 0.04), w * 0.42, discs.first);
    _disc(canvas, Offset(w * 0.02, h * 0.42), w * 0.46, discs.last);
    _disc(canvas, Offset(w * 0.98, h * 0.62), w * 0.34, discs.first);
    _disc(canvas, Offset(w * 0.22, h * 0.98), w * 0.40, discs.last);
  }

  void _disc(Canvas canvas, Offset center, double radius, Color color) {
    if (soft) {
      final glow = Rect.fromCircle(center: center, radius: radius * 1.7);
      canvas.drawRect(
        glow,
        Paint()
          ..shader = RadialGradient(colors: [
            color,
            color.withValues(alpha: color.a * 0.45),
            color.withValues(alpha: 0),
          ], stops: const [0, 0.45, 1]).createShader(glow),
      );
      return;
    }
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          colors: [color, color.withValues(alpha: color.a * 0.25)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.gradient != gradient || old.discs != discs || old.soft != soft;
}

/// The frame every non-running screen uses: backdrop, a floating glass toolbar,
/// and an optional floating [dock] / [action]. Content scrolls underneath them.
class GlassScaffold extends ConsumerWidget {
  const GlassScaffold({
    super.key,
    required this.title,
    required this.bodyBuilder,
    this.actions = const [],
    this.action,
    this.dock,
  });

  final String title;

  /// Builds the content. The padding clears the toolbar, dock and [action], so
  /// a scroll view should use it as its own padding.
  final Widget Function(BuildContext context, EdgeInsets padding) bodyBuilder;

  /// Icon buttons at the right end of the toolbar.
  final List<Widget> actions;

  /// The screen's prominent floating button.
  final Widget? action;

  /// Full-width glass pane docked at the bottom.
  final Widget? dock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final light = Theme.of(context).brightness == Brightness.light;
    final top = ref.watch(currentThemeProvider).backgroundGradient.first;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Without this the status bar icons stay white on the light theme.
      value: (light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light)
          .copyWith(statusBarColor: Colors.transparent),
      child: GlassBackground(
        softGlow: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          extendBodyBehindAppBar: true,
          appBar: _GlassToolbar(title: title, actions: actions),
          floatingActionButton: action,
          bottomNavigationBar: dock == null
              ? null
              : SafeArea(
                  top: false,
                  minimum: const EdgeInsets.all(Insets.lg),
                  child: dock!,
                ),
          body: Builder(builder: (context) {
            // The Scaffold reports its bars through the body's MediaQuery.
            final bars = MediaQuery.paddingOf(context);
            return Stack(
              fit: StackFit.expand,
              children: [
                bodyBuilder(
                  context,
                  EdgeInsets.fromLTRB(
                    Insets.lg,
                    bars.top + Insets.sm,
                    Insets.lg,
                    bars.bottom + Insets.lg + (action == null ? 0 : 72),
                  ),
                ),
                // Fade content out under the status bar, so the clock stays
                // readable while rows scroll past the toolbar.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: bars.top - _GlassToolbar._height / 2,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.45, 1],
                          colors: [
                            top.withValues(alpha: 0.94),
                            top.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _GlassToolbar extends StatelessWidget implements PreferredSizeWidget {
  const _GlassToolbar({required this.title, required this.actions});

  static const _height = 56.0;

  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(_height + Insets.sm);

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final fg = GlassColors.onGlass(Theme.of(context).brightness);
    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.lg,
          MediaQuery.paddingOf(context).top + Insets.xs, Insets.lg, Insets.xs),
      child: Glass(
        padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
        child: SizedBox(
          height: _height,
          child: IconTheme.merge(
            data: IconThemeData(color: fg),
            child: Row(
              children: [
                if (canPop)
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    color: fg,
                    tooltip: '返回',
                    onPressed: () => Navigator.maybePop(context),
                  )
                else
                  const SizedBox(width: Insets.lg),
                const SizedBox(width: Insets.xs),
                Expanded(
                  child: Text(
                    title,
                    style: AppText.screenTitle.copyWith(color: fg),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The phase color plus a darker shade of itself, so it reads as a gradient
/// while the phase color still dominates.
List<Color> phaseGradient(Color phase) => [
      phase,
      Color.lerp(phase, Colors.black, 0.45)!,
    ];
