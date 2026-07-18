import 'package:json_annotation/json_annotation.dart';

part 'interval_block.g.dart';

/// A single block in a circuit workout: one exercise with its own work and
/// rest durations. Pure data holder — logic lives in application scripts.
@JsonSerializable()
class IntervalBlock {
  final String name;
  final int workSeconds;
  final int restSeconds;

  const IntervalBlock({
    required this.name,
    required this.workSeconds,
    required this.restSeconds,
  });

  IntervalBlock copyWith({
    String? name,
    int? workSeconds,
    int? restSeconds,
  }) {
    return IntervalBlock(
      name: name ?? this.name,
      workSeconds: workSeconds ?? this.workSeconds,
      restSeconds: restSeconds ?? this.restSeconds,
    );
  }

  factory IntervalBlock.fromJson(Map<String, dynamic> json) =>
      _$IntervalBlockFromJson(json);

  Map<String, dynamic> toJson() => _$IntervalBlockToJson(this);
}
