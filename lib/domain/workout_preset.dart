import 'package:json_annotation/json_annotation.dart';

import 'interval_block.dart';

part 'workout_preset.g.dart';

enum WorkoutMode { simple, circuit }

/// A saved workout configuration the user can pick and run.
///
/// - [WorkoutMode.simple]: a single exercise = [workSeconds] work + [restSeconds]
///   rest, repeated [sets] times.
/// - [WorkoutMode.circuit]: a sequence of [blocks], optionally repeated [repeat]
///   times, each block having its own name/work/rest.
///
/// Both modes are flattened into `List<Segment>` by CompileWorkoutScript, so the
/// rest of the app treats them uniformly.
@JsonSerializable(explicitToJson: true)
class WorkoutPreset {
  final String id;
  final String name;
  final WorkoutMode mode;

  /// Preparation countdown before the first work segment, in seconds.
  final int prepSeconds;

  // --- simple mode ---
  final int workSeconds;
  final int restSeconds;
  final int sets;

  // --- circuit mode ---
  final List<IntervalBlock> blocks;

  /// How many times the whole circuit repeats (circuit mode only).
  final int repeat;

  const WorkoutPreset({
    required this.id,
    required this.name,
    required this.mode,
    this.prepSeconds = 5,
    this.workSeconds = 30,
    this.restSeconds = 15,
    this.sets = 8,
    this.blocks = const [],
    this.repeat = 1,
  });

  WorkoutPreset copyWith({
    String? id,
    String? name,
    WorkoutMode? mode,
    int? prepSeconds,
    int? workSeconds,
    int? restSeconds,
    int? sets,
    List<IntervalBlock>? blocks,
    int? repeat,
  }) {
    return WorkoutPreset(
      id: id ?? this.id,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      prepSeconds: prepSeconds ?? this.prepSeconds,
      workSeconds: workSeconds ?? this.workSeconds,
      restSeconds: restSeconds ?? this.restSeconds,
      sets: sets ?? this.sets,
      blocks: blocks ?? this.blocks,
      repeat: repeat ?? this.repeat,
    );
  }

  factory WorkoutPreset.fromJson(Map<String, dynamic> json) =>
      _$WorkoutPresetFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutPresetToJson(this);
}
