import '../../domain/workout_session.dart';

/// Manual control Transaction Scripts (pause/resume, skip, previous). All pure —
/// they take the current session and return the next one. The foreground
/// service applies these in response to UI taps or notification buttons.

/// Toggle between running and paused. Finished sessions are unchanged.
WorkoutSession pauseResume(WorkoutSession session) {
  switch (session.status) {
    case SessionStatus.running:
      return session.copyWith(status: SessionStatus.paused);
    case SessionStatus.paused:
      return session.copyWith(status: SessionStatus.running);
    case SessionStatus.finished:
      return session;
  }
}

/// Start the same workout over from its first segment, running.
WorkoutSession restartSession(WorkoutSession session) => session.copyWith(
      currentIndex: 0,
      remainingSeconds: session.segments.first.seconds,
      status: SessionStatus.running,
    );

/// Jump to the start of the next segment. On the last segment this finishes the
/// workout. Preserves the running/paused status.
WorkoutSession skipSegment(WorkoutSession session) {
  if (session.status == SessionStatus.finished) return session;
  if (session.isLastSegment) {
    return session.copyWith(
      remainingSeconds: 0,
      status: SessionStatus.finished,
    );
  }
  final nextIndex = session.currentIndex + 1;
  return session.copyWith(
    currentIndex: nextIndex,
    remainingSeconds: session.segments[nextIndex].seconds,
  );
}

/// Go back to the start of the previous segment. If we're more than 1 second
/// into the current segment, restart it instead (matches typical timer UX).
/// A finished workout returns to the last segment, running.
WorkoutSession previousSegment(WorkoutSession session) {
  if (session.status == SessionStatus.finished) {
    final lastIndex = session.segments.length - 1;
    return session.copyWith(
      currentIndex: lastIndex,
      remainingSeconds: session.segments[lastIndex].seconds,
      status: SessionStatus.running,
    );
  }

  final elapsed = session.current.seconds - session.remainingSeconds;
  if (elapsed > 1 || session.isFirstSegment) {
    // Restart the current segment.
    return session.copyWith(remainingSeconds: session.current.seconds);
  }
  final prevIndex = session.currentIndex - 1;
  return session.copyWith(
    currentIndex: prevIndex,
    remainingSeconds: session.segments[prevIndex].seconds,
  );
}
