import 'package:flutter/material.dart';

import '../../domain/segment.dart';
import '../theme/app_theme.dart';

/// Renders a compiled workout as a proportional bar: each segment's width is
/// its share of the total time, coloured by phase. Gives an at-a-glance sense
/// of the work/rest rhythm on the running screen.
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
