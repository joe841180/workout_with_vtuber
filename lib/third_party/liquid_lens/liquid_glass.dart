// liquid_glass.dart
// LiquidLens — Flutter port of Apple's "Liquid Glass".
// Copyright (c) 2026 Ashutosh Sharma (DevBehindYou), MIT License (see LICENSE).
// Source: https://github.com/DevBehindYou/LiquidLens @ 0dc4b52,
//         packages/flutter/liquid_glass.dart
// ---------------------------------------------------------------------------
//   • LiquidGlass            → blur + tint + specular rim + shadow (fallback).
//   • LiquidGlassRefractive  → GENUINE edge refraction via liquid_glass.frag.
//
// LOCAL PATCHES (keep when updating from upstream):
//   1. The refraction shader is driven from a compositing layer that knows where
//      the pane is on screen, every frame. Upstream passes the element size in a
//      uniform the engine overwrites, so its panes show no refraction at all.
//      See also the notes in shaders/liquid_glass.frag.
//   2. `size` is optional: a pane can size itself to its child.
//   3. Both widgets share one skin (tint + specular sheen + rim + shadow), and
//      the shadow is painted only OUTSIDE the pane; upstream's shadow sits
//      behind the translucent glass and turns it muddy grey.
//   4. Falls back to LiquidGlass when Impeller's shader filter is unavailable.
//   5. The refractive pane clips to a rect LARGER than itself and the shader
//      masks the rounded shape. The engine only captures the backdrop inside the
//      clip, while the rim samples up to `refraction` px outside the pane; with
//      a tight clip those samples are empty and show up as a boxy inner frame.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

enum LiquidGlassVariant { regular, clear }

/// Glassmorphism layer: blur + tint + specular rim + shadow. No dependencies.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.blur = 12,
    this.variant = LiquidGlassVariant.regular,
    this.tint,
    this.tintOpacity = 0.10,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final double borderRadius;
  final double blur; // backdrop blur sigma
  final LiquidGlassVariant variant;
  final Color? tint; // semantic tint (optional)
  final double tintOpacity;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bool clear = variant == LiquidGlassVariant.clear;
    final double sigma = clear ? blur.clamp(0, 4).toDouble() : blur;
    return _GlassSkin(
      borderRadius: borderRadius,
      tint: tint,
      tintOpacity: clear ? tintOpacity * 0.35 : tintOpacity,
      padding: padding,
      backdrop: (child) => ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// TRUE refraction using the bundled fragment shader (liquid_glass.frag).
/// Load once at app start:  await LiquidGlassRefractive.load();
class LiquidGlassRefractive extends StatelessWidget {
  const LiquidGlassRefractive({
    super.key,
    required this.child,
    this.size,
    this.borderRadius = 28,
    this.bezel = 22, // refracting edge band (px)
    this.refraction = 18, // displacement scale (px)
    this.blur = 3,
    this.tint,
    this.tintOpacity = 0.10,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;

  /// Fixed size, or null to size the pane to its [child].
  final Size? size;
  final double borderRadius, bezel, refraction, blur, tintOpacity;
  final Color? tint;
  final EdgeInsetsGeometry padding;

  static ui.FragmentProgram? _program;

  /// Compile the refraction shader once at startup. [asset] must match the path
  /// registered under `flutter: shaders:` in pubspec.yaml.
  static Future<void> load([String asset = 'shaders/liquid_glass.frag']) async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    _program ??= await ui.FragmentProgram.fromAsset(asset);
  }

  @override
  Widget build(BuildContext context) {
    final program = _program;
    final Widget pane;
    if (program == null) {
      // If the shader isn't loaded, degrade to the blur-only glass layer.
      pane = LiquidGlass(
        borderRadius: borderRadius,
        blur: blur,
        tint: tint,
        tintOpacity: tintOpacity,
        padding: padding,
        child: child,
      );
    } else {
      pane = _GlassSkin(
        borderRadius: borderRadius,
        tint: tint,
        tintOpacity: tintOpacity,
        padding: padding,
        backdrop: (child) => ClipRect(
          clipper: _CaptureClipper(refraction + blur * 3),
          child: _RefractiveBackdrop(
            program: program,
            borderRadius: borderRadius,
            bezel: bezel,
            refraction: refraction,
            blur: blur,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: child,
            ),
          ),
        ),
        child: child,
      );
    }
    return size == null ? pane : SizedBox.fromSize(size: size, child: pane);
  }
}

/// Everything above the backdrop filter: tint, specular sheen, rim and an
/// adaptive drop shadow that lifts the pane off the content.
class _GlassSkin extends StatelessWidget {
  const _GlassSkin({
    required this.borderRadius,
    required this.tint,
    required this.tintOpacity,
    required this.padding,
    required this.backdrop,
    required this.child,
  });

  final double borderRadius;
  final Color? tint;
  final double tintOpacity;
  final EdgeInsetsGeometry padding;
  final Widget Function(Widget child) backdrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return CustomPaint(
      painter: _OuterShadowPainter(borderRadius),
      child: backdrop(
        DecoratedBox(
          decoration: BoxDecoration(
            color: (tint ?? Colors.white).withValues(alpha: tintOpacity),
            borderRadius: radius,
          ),
          child: DecoratedBox(
            // specular: bright top-leading fading to a soft bottom-trailing glint
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.02),
                  Colors.white.withValues(alpha: 0.10),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Paints the pane's shadow with the pane itself cut out, so the glass never
/// refracts (or gets darkened by) its own shadow.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter(this.borderRadius);

  final double borderRadius;

  static const _shadows = [
    BoxShadow(color: Color(0x29000000), blurRadius: 28, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pane = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(borderRadius));
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(pane));
    for (final s in _shadows) {
      canvas.drawRRect(pane.shift(s.offset), s.toPaint());
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) =>
      old.borderRadius != borderRadius;
}

/// Clips to the pane plus the margin its rim samples from; see patch 5.
class _CaptureClipper extends CustomClipper<Rect> {
  const _CaptureClipper(this.margin);

  final double margin;

  @override
  Rect getClip(Size size) => (Offset.zero & size).inflate(margin);

  @override
  bool shouldReclip(_CaptureClipper old) => old.margin != margin;
}

class _RefractiveBackdrop extends SingleChildRenderObjectWidget {
  const _RefractiveBackdrop({
    required this.program,
    required this.borderRadius,
    required this.bezel,
    required this.refraction,
    required this.blur,
    required super.child,
  });

  final ui.FragmentProgram program;
  final double borderRadius, bezel, refraction, blur;

  @override
  _RenderRefractiveBackdrop createRenderObject(BuildContext context) =>
      _RenderRefractiveBackdrop(this);

  @override
  void updateRenderObject(
          BuildContext context, _RenderRefractiveBackdrop renderObject) =>
      renderObject.config = this;
}

class _RenderRefractiveBackdrop extends RenderProxyBox {
  _RenderRefractiveBackdrop(this._config);

  _RefractiveBackdrop _config;
  set config(_RefractiveBackdrop value) {
    _config = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  _RefractionLayer? get layer => super.layer as _RefractionLayer?;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    final target = layer ??= _RefractionLayer();
    target
      ..config = _config
      ..rect = offset & size;
    context.pushLayer(target, super.paint, offset);
  }
}

/// A backdrop-filter layer that resolves the pane's on-screen rect while the
/// scene is being built. Doing it here rather than at paint time keeps the lens
/// glued to the pane during scrolls and route transitions, which move layers
/// without repainting them.
class _RefractionLayer extends ContainerLayer {
  late _RefractiveBackdrop config;
  Rect rect = Rect.zero;
  ui.FragmentShader? _shader;

  @override
  bool get alwaysNeedsAddToScene => true;

  /// Layer coordinates → physical screen pixels (the root layer applies the
  /// device pixel ratio).
  Matrix4 _toScreen() {
    final chain = <Layer>[this];
    for (var l = parent; l != null; l = l.parent) {
      chain.add(l);
    }
    final transform = Matrix4.identity();
    for (var i = chain.length - 1; i > 0; i--) {
      (chain[i] as ContainerLayer).applyTransform(chain[i - 1], transform);
    }
    return transform;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final px = MatrixUtils.transformRect(_toScreen(), rect);
    final scale = rect.width == 0 ? 1.0 : px.width / rect.width;
    final halfMin = math.min(rect.width, rect.height) / 2;
    final shader = (_shader ??= config.program.fragmentShader())
      // floats 0-1 (uSize) are filled in by the engine
      ..setFloat(2, px.left)
      ..setFloat(3, px.top)
      ..setFloat(4, px.width)
      ..setFloat(5, px.height)
      ..setFloat(6, math.min(config.borderRadius, halfMin) * scale)
      // like the web engine, never let the bezel swallow a small control
      ..setFloat(7, math.min(config.bezel, halfMin * 0.9) * scale)
      ..setFloat(8, config.refraction * scale);

    final refract = ui.ImageFilter.shader(shader);
    engineLayer = builder.pushBackdropFilter(
      config.blur <= 0
          ? refract
          : ui.ImageFilter.compose(
              outer: refract,
              inner: ui.ImageFilter.blur(
                sigmaX: config.blur,
                sigmaY: config.blur,
              ),
            ),
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }

  @override
  void dispose() {
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }
}
