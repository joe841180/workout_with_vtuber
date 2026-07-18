import 'package:json_annotation/json_annotation.dart';

import 'segment.dart';

part 'workout_session.g.dart';

enum SessionStatus { running, paused, finished }

/// Immutable snapshot of a workout in progress. This is the single source of
/// truth that lives in the foreground-service isolate and is sent to the UI on
/// every change. All transitions produce a *new* WorkoutSession via application
/// scripts (tick / pause / skip / previous) — never mutated in place.
@JsonSerializable(explicitToJson: true)
class WorkoutSession {
  final String presetId;
  final String presetName;
  final List<Segment> segments;

  /// Index into [segments] of the currently active segment.
  final int currentIndex;

  /// Seconds remaining in the current segment.
  final int remainingSeconds;

  final SessionStatus status;

  const WorkoutSession({
    required this.presetId,
    required this.presetName,
    required this.segments,
    required this.currentIndex,
    required this.remainingSeconds,
    required this.status,
  });

  Segment get current => segments[currentIndex];

  bool get isLastSegment => currentIndex >= segments.length - 1;

  bool get isFirstSegment => currentIndex <= 0;

  WorkoutSession copyWith({
    int? currentIndex,
    int? remainingSeconds,
    SessionStatus? status,
  }) {
    return WorkoutSession(
      presetId: presetId,
      presetName: presetName,
      segments: segments,
      currentIndex: currentIndex ?? this.currentIndex,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      status: status ?? this.status,
    );
  }

  factory WorkoutSession.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionFromJson(json);

  Map<String, dynamic> toJson() => _$WorkoutSessionToJson(this);
}
