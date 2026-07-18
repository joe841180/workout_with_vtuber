// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'segment.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Segment _$SegmentFromJson(Map<String, dynamic> json) => Segment(
  type: $enumDecode(_$SegmentTypeEnumMap, json['type']),
  label: json['label'] as String,
  seconds: (json['seconds'] as num).toInt(),
  setIndex: (json['setIndex'] as num?)?.toInt() ?? 0,
  totalSets: (json['totalSets'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$SegmentToJson(Segment instance) => <String, dynamic>{
  'type': _$SegmentTypeEnumMap[instance.type]!,
  'label': instance.label,
  'seconds': instance.seconds,
  'setIndex': instance.setIndex,
  'totalSets': instance.totalSets,
};

const _$SegmentTypeEnumMap = {
  SegmentType.prep: 'prep',
  SegmentType.work: 'work',
  SegmentType.rest: 'rest',
};
