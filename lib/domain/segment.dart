import 'package:json_annotation/json_annotation.dart';

part 'segment.g.dart';

enum SegmentType { prep, work, rest }

/// A single flattened time slice of a running workout. A whole workout is a
/// `List<Segment>` produced by CompileWorkoutScript. Serializable so it can be
/// passed to / restored in the foreground-service isolate.
@JsonSerializable()
class Segment {
  final SegmentType type;

  /// Display label, e.g. "深蹲", "休息", "預備".
  final String label;

  final int seconds;

  /// 1-based index of the current set/round; 0 for prep.
  final int setIndex;

  /// Total number of sets/rounds this segment belongs to, for "3/8" display.
  final int totalSets;

  const Segment({
    required this.type,
    required this.label,
    required this.seconds,
    this.setIndex = 0,
    this.totalSets = 0,
  });

  factory Segment.fromJson(Map<String, dynamic> json) =>
      _$SegmentFromJson(json);

  Map<String, dynamic> toJson() => _$SegmentToJson(this);
}
