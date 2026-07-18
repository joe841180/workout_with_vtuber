import '../../domain/segment.dart';
import '../../domain/workout_session.dart';

/// Declarative side effects a script asks the infrastructure (imperative shell)
/// to perform. Scripts never play audio or touch notifications directly.
///
/// The sound effects are theme-bound: infrastructure maps each of these to the
/// current theme's [SoundPack]. "Big loop" = the whole workout; "small loop" =
/// one work interval (一組運動).
enum WorkoutEffect {
  /// Short tick for the final 5-second countdown of a segment.
  countdown,

  /// The whole workout begins.
  bigLoopStart,

  /// The whole workout finished.
  bigLoopEnd,

  /// A work interval begins (entering a work segment).
  smallLoopStart,

  /// A work interval ends (leaving a work segment).
  smallLoopEnd,

  /// The notification text should be refreshed.
  updateNotification,
}

/// Result of advancing a session by one second.
class TickResult {
  final WorkoutSession session;
  final List<WorkoutEffect> effects;

  const TickResult(this.session, this.effects);
}

/// The sound effects that should play when a segment [from] ends and [to]
/// begins. Pure helper reused by [tick] and the manual control handler.
/// - leaving a work segment  -> smallLoopEnd
/// - entering a work segment -> smallLoopStart
List<WorkoutEffect> transitionEffects(Segment? from, Segment to) {
  final effects = <WorkoutEffect>[];
  if (from != null && from.type == SegmentType.work) {
    effects.add(WorkoutEffect.smallLoopEnd);
  }
  if (to.type == SegmentType.work) {
    effects.add(WorkoutEffect.smallLoopStart);
  }
  return effects;
}

/// Transaction Script: advance a session by exactly one second. Pure function —
/// returns the next session plus the effects the shell should run.
///
/// Behaviour:
/// - Paused / finished sessions are returned unchanged with no effects.
/// - Counts [remainingSeconds] down. The last 5 seconds emit [countdown].
/// - On a segment boundary, emits [smallLoopStart]/[smallLoopEnd] per
///   [transitionEffects]; when the whole workout ends, emits [bigLoopEnd].
TickResult tick(WorkoutSession session) {
  if (session.status != SessionStatus.running) {
    return TickResult(session, const []);
  }

  final remaining = session.remainingSeconds - 1;

  if (remaining > 0) {
    final effects = <WorkoutEffect>[WorkoutEffect.updateNotification];
    if (remaining <= 5) {
      effects.add(WorkoutEffect.countdown);
    }
    return TickResult(
      session.copyWith(remainingSeconds: remaining),
      effects,
    );
  }

  // Current segment elapsed. Advance.
  if (session.isLastSegment) {
    return TickResult(
      session.copyWith(
        remainingSeconds: 0,
        status: SessionStatus.finished,
      ),
      const [WorkoutEffect.bigLoopEnd, WorkoutEffect.updateNotification],
    );
  }

  final nextIndex = session.currentIndex + 1;
  final nextSegment = session.segments[nextIndex];
  return TickResult(
    session.copyWith(
      currentIndex: nextIndex,
      remainingSeconds: nextSegment.seconds,
    ),
    [
      ...transitionEffects(session.current, nextSegment),
      WorkoutEffect.updateNotification,
    ],
  );
}
