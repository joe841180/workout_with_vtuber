// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkoutSession _$WorkoutSessionFromJson(Map<String, dynamic> json) =>
    WorkoutSession(
      presetId: json['presetId'] as String,
      presetName: json['presetName'] as String,
      segments: (json['segments'] as List<dynamic>)
          .map((e) => Segment.fromJson(e as Map<String, dynamic>))
          .toList(),
      currentIndex: (json['currentIndex'] as num).toInt(),
      remainingSeconds: (json['remainingSeconds'] as num).toInt(),
      status: $enumDecode(_$SessionStatusEnumMap, json['status']),
    );

Map<String, dynamic> _$WorkoutSessionToJson(WorkoutSession instance) =>
    <String, dynamic>{
      'presetId': instance.presetId,
      'presetName': instance.presetName,
      'segments': instance.segments.map((e) => e.toJson()).toList(),
      'currentIndex': instance.currentIndex,
      'remainingSeconds': instance.remainingSeconds,
      'status': _$SessionStatusEnumMap[instance.status]!,
    };

const _$SessionStatusEnumMap = {
  SessionStatus.running: 'running',
  SessionStatus.paused: 'paused',
  SessionStatus.finished: 'finished',
};
