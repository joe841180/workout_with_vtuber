import 'package:flutter/material.dart';

import '../../domain/segment.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';

/// Renders a compiled workout as a proportional bar: each segment's width is
/// its share of the total time, coloured by phase. Gives an at-a-glance sense
/// of the work/rest rhythm on the list card and live in the editor preview.
class TimelineStrip extends StatelessWidget {
  const TimelineStrip({
    super.key,
    required this.segments,
    required this.phase,
    this.height = 8,
    this.gap = 2,
  });

  final List<Segment> segments;
  final PhaseColors phase;
  final double height;
  final double gap;

  Color _colorFor(SegmentType type) {
    switch (type) {
      case SegmentType.prep:
        return phase.prep;
      case SegmentType.work:
        return phase.work;
      case SegmentType.rest:
        return phase.rest;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return SizedBox(height: height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Row(
          // Stretch so the coloured bars fill the strip height; without this
          // the height-less DecoratedBoxes collapse to 0px and paint nothing.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              Expanded(
                // Flex must be an int; scale seconds up so short segments still
                // get a proportional (non-zero) slice.
                flex: (segments[i].seconds * 10).clamp(1, 1 << 30),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _colorFor(segments[i].type),
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
              if (i != segments.length - 1) SizedBox(width: gap),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small colour-key row explaining the strip (運動 / 休息 / 預備).
class TimelineLegend extends StatelessWidget {
  const TimelineLegend({super.key, required this.phase, this.showPrep = false});

  final PhaseColors phase;
  final bool showPrep;

  @override
  Widget build(BuildContext context) {
    final muted = GlassColors.onGlassMuted(Theme.of(context).brightness);
    return Row(
      children: [
        if (showPrep) ...[
          _dot(phase.prep),
          Text(' 預備', style: AppText.meta.copyWith(color: muted)),
          const SizedBox(width: Insets.md),
        ],
        _dot(phase.work),
        Text(' 運動', style: AppText.meta.copyWith(color: muted)),
        const SizedBox(width: Insets.md),
        _dot(phase.rest),
        Text(' 休息', style: AppText.meta.copyWith(color: muted)),
      ],
    );
  }

  Widget _dot(Color c) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}
