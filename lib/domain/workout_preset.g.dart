// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_preset.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutPreset _$WorkoutPresetFromJson(Map<String, dynamic> json) =>
    WorkoutPreset(
      id: json['id'] as String,
      name: json['name'] as String,
      mode: $enumDecode(_$WorkoutModeEnumMap, json['mode']),
      prepSeconds: (json['prepSeconds'] as num?)?.toInt() ?? 5,
      workSeconds: (json['workSeconds'] as num?)?.toInt() ?? 30,
      restSeconds: (json['restSeconds'] as num?)?.toInt() ?? 15,
      sets: (json['sets'] as num?)?.toInt() ?? 8,
      blocks:
          (json['blocks'] as List<dynamic>?)
              ?.map((e) => IntervalBlock.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      repeat: (json['repeat'] as num?)?.toInt() ?? 1,
    );

Map<String, dynamic> _$WorkoutPresetToJson(WorkoutPreset instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'mode': _$WorkoutModeEnumMap[instance.mode]!,
      'prepSeconds': instance.prepSeconds,
      'workSeconds': instance.workSeconds,
      'restSeconds': instance.restSeconds,
      'sets': instance.sets,
      'blocks': instance.blocks.map((e) => e.toJson()).toList(),
      'repeat': instance.repeat,
    };

const _$WorkoutModeEnumMap = {
  WorkoutMode.simple: 'simple',
  WorkoutMode.circuit: 'circuit',
};
