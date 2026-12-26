import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/segment.dart';

/// Draws a compiled workout as a skyline: width is time, height is effort. Work
/// stands tall, rest stays low, so the rhythm reads without relying on hue.
/// Meant to sit flush on the bottom edge of a card.
class RhythmBars extends StatelessWidget {
  const RhythmBars({super.key, required this.segments, this.height = 36});

  final List<Segment> segments;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      size: Size(double.infinity, height),
      painter: _RhythmPainter(
        segments,
        work: scheme.primary,
        idle: scheme.onSurface.withValues(alpha: 0.16),
      ),
    );
  }
}

class _RhythmPainter extends CustomPainter {
  const _RhythmPainter(this.segments, {required this.work, required this.idle});

  final List<Segment> segments;
  final Color work;
  final Color idle;

  static const _restHeight = 0.26;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold(0, (sum, s) => sum + s.seconds);
    if (total == 0) return;
    // Long workouts have more segments than there is room for full gaps.
    final gap = math.min(3.0, size.width / segments.length * 0.25);
    final perSecond = (size.width - gap * (segments.length - 1)) / total;

    final workPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [work.withValues(alpha: 0.62), work.withValues(alpha: 0.10)],
      ).createShader(Offset.zero & size);
    final idlePaint = Paint()..color = idle;

    var x = 0.0;
    for (final segment in segments) {
      final isWork = segment.type == SegmentType.work;
      final width = segment.seconds * perSecond;
      final height = size.height * (isWork ? 1 : _restHeight);
      final radius = Radius.circular(math.min(4, width / 2));
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          x, size.height - height, x + width, size.height,
          topLeft: radius,
          topRight: radius,
        ),
        isWork ? workPaint : idlePaint,
      );
      x += width + gap;
    }
  }

  @override
  bool shouldRepaint(_RhythmPainter old) =>
      old.segments != segments || old.work != work || old.idle != idle;
}
