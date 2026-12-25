import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/session/session_queries.dart';
import '../../domain/segment.dart';
import '../../domain/workout_session.dart';
import '../providers.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../theme/glass.dart';

/// Docked on the home screen while a workout is on: shows what is happening and
/// is the way back into it after leaving the running screen.
class ActiveSessionBar extends ConsumerWidget {
  const ActiveSessionBar({
    super.key,
    required this.session,
    required this.phase,
    required this.onOpen,
  });

  final WorkoutSession session;
  final PhaseColors phase;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(workoutServiceProvider);
    final finished = session.status == SessionStatus.finished;
    final paused = session.status == SessionStatus.paused;
    const fg = Colors.white;

    return Glass(
      // Darkened a little: white text has to hold up over a light home screen.
      tint: Color.lerp(phase.forSession(session), Colors.black, 0.22),
      tintOpacity: 0.90,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.pane),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Insets.lg, Insets.sm, Insets.sm, Insets.sm),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      finished
                          ? '完成！'
                          : '${phaseLabel(session, session.current)} '
                              '${formatDuration(session.remainingSeconds)}',
                      style: AppText.cardTitle.copyWith(
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (paused) '已暫停',
                        session.presetName,
                        if (!finished)
                          '剩餘 ${formatDuration(remainingTotalSeconds(session))}',
                      ].join(' · '),
                      style: AppText.meta.copyWith(color: fg),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                color: fg,
                iconSize: 30,
                icon: Icon(finished
                    ? Icons.close
                    : (paused ? Icons.play_arrow : Icons.pause)),
                tooltip: finished ? '關閉' : (paused ? '繼續' : '暫停'),
                onPressed: finished ? service.stop : service.pause,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension SessionPhase on PhaseColors {
  /// Background color for the session's current state.
  Color forSession(WorkoutSession session) {
    if (session.status == SessionStatus.finished) return finished;
    if (session.status == SessionStatus.paused) return const Color(0xFF37474F);
    return switch (session.current.type) {
      SegmentType.prep => prep,
      SegmentType.work => work,
      SegmentType.rest => rest,
    };
  }
}

/// 預備 / 運動 / 休息, or the exercise name in a circuit. In a simple preset the
/// compiler labels every work segment with the preset name, which the screen
/// already shows as its title, so that case reads 運動 instead.
String phaseLabel(WorkoutSession session, Segment seg) => switch (seg.type) {
      SegmentType.prep => '預備',
      SegmentType.rest => '休息',
      SegmentType.work => seg.label == session.presetName ? '運動' : seg.label,
    };
