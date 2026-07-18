// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'interval_block.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

IntervalBlock _$IntervalBlockFromJson(Map<String, dynamic> json) =>
    IntervalBlock(
      name: json['name'] as String,
      workSeconds: (json['workSeconds'] as num).toInt(),
      restSeconds: (json['restSeconds'] as num).toInt(),
    );

Map<String, dynamic> _$IntervalBlockToJson(IntervalBlock instance) =>
    <String, dynamic>{
      'name': instance.name,
      'workSeconds': instance.workSeconds,
      'restSeconds': instance.restSeconds,
    };
