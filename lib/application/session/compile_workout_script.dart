import '../../domain/segment.dart';
import '../../domain/workout_preset.dart';

/// Transaction Script: flatten a preset (simple or circuit) into the ordered
/// list of Segments that a session plays through. Pure function.
///
/// Rules:
/// - A leading prep segment is added when prepSeconds > 0.
/// - Rest segments with 0 seconds are skipped (e.g. no rest after the very last
///   work segment, or blocks configured with 0 rest).
List<Segment> compileWorkout(WorkoutPreset preset) {
  final segments = <Segment>[];

  if (preset.prepSeconds > 0) {
    segments.add(Segment(
      type: SegmentType.prep,
      label: '預備',
      seconds: preset.prepSeconds,
    ));
  }

  switch (preset.mode) {
    case WorkoutMode.simple:
      final total = preset.sets;
      for (var i = 1; i <= total; i++) {
        segments.add(Segment(
          type: SegmentType.work,
          label: preset.name,
          seconds: preset.workSeconds,
          setIndex: i,
          totalSets: total,
        ));
        final isLast = i == total;
        if (!isLast && preset.restSeconds > 0) {
          segments.add(Segment(
            type: SegmentType.rest,
            label: '休息',
            seconds: preset.restSeconds,
            setIndex: i,
            totalSets: total,
          ));
        }
      }
      break;

    case WorkoutMode.circuit:
      final repeat = preset.repeat < 1 ? 1 : preset.repeat;
      final blocks = preset.blocks;
      final flat = <Segment>[];
      for (var r = 1; r <= repeat; r++) {
        for (var b = 0; b < blocks.length; b++) {
          final block = blocks[b];
          flat.add(Segment(
            type: SegmentType.work,
            label: block.name,
            seconds: block.workSeconds,
            setIndex: r,
            totalSets: repeat,
          ));
          if (block.restSeconds > 0) {
            flat.add(Segment(
              type: SegmentType.rest,
              label: '休息',
              seconds: block.restSeconds,
              setIndex: r,
              totalSets: repeat,
            ));
          }
        }
      }
      // Drop a trailing rest segment (rest after the final block of the final
      // round is pointless).
      if (flat.isNotEmpty && flat.last.type == SegmentType.rest) {
        flat.removeLast();
      }
      segments.addAll(flat);
      break;
  }

  return segments;
}
