import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';
import 'theme_provider.dart';
import 'video_background.dart';

/// Paints the current theme's background gradient behind [child] so glass
/// surfaces have something to blur. Every screen wraps its body in this.
///
/// Pass [gradientOverride] when a screen wants its own backdrop (the running
/// screen uses the phase color so work/rest stays recognisable at a glance).
/// Immersive themes with a video play it instead, unless overridden.
class GlassBackground extends ConsumerWidget {
  const GlassBackground({
    super.key,
    required this.child,
    this.gradientOverride,
    this.allowVideo = false,
  });

  final Widget child;
  final List<Color>? gradientOverride;

  /// Only the running screen opts into the theme's background video.
  final bool allowVideo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(currentThemeProvider);
    final colors = gradientOverride ?? theme.backgroundGradient;
    final gradient = _gradient(colors);

    final Widget backdrop;
    if (allowVideo && gradientOverride == null && theme.backgroundVideo != null) {
      backdrop = VideoBackground(
        asset: theme.backgroundVideo!,
        fallback: gradient,
      );
    } else {
      backdrop = gradient;
    }

    return Stack(
      fit: StackFit.expand,
      children: [backdrop, child],
    );
  }

  static Widget _gradient(List<Color> colors) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      );
}

/// Convenience: a Scaffold that is transparent over a [GlassBackground], with a
/// transparent AppBar. Use for every screen so the backdrop is continuous.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    required this.body,
    this.title,
    this.actions,
    this.leading,
    this.floatingActionButton,
    this.gradientOverride,
    this.allowVideo = false,
    this.showAppBar = true,
  });

  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget? floatingActionButton;
  final List<Color>? gradientOverride;
  final bool allowVideo;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      gradientOverride: gradientOverride,
      allowVideo: allowVideo,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: showAppBar
            ? AppBar(
                title: title == null ? null : Text(title!),
                actions: actions,
                leading: leading,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
              )
            : null,
        floatingActionButton: floatingActionButton,
        body: body,
      ),
    );
  }
}

/// The phase-color backdrop for the running screen: the phase color plus a
/// darker shade of itself, so it reads as a gradient for glass while the phase
/// color still dominates.
List<Color> phaseGradient(Color phase) => [
      phase,
      Color.lerp(phase, Colors.black, 0.45)!,
    ];

/// The theme's identity gradient (used by picker cards / immersive backdrops).
List<Color> identityGradient(AppThemeDef theme) => theme.gradient;
