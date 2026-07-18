import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/session_queries.dart';
import '../domain/segment.dart';
import '../domain/workout_session.dart';
import 'providers.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass_background.dart';
import 'theme/glass_panel.dart';
import 'theme/theme_provider.dart';
import 'widgets/timeline_strip.dart';

/// The screen you stare at mid-workout. Always rendered as a dark, saturated
/// surface (regardless of the app's light/dark theme) so the phase colour reads
/// instantly at arm's length and white text stays legible on it.
class RunningScreen extends ConsumerWidget {
  const RunningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sessionStreamProvider);
    final service = ref.read(workoutServiceProvider);
    final theme = ref.watch(currentThemeProvider);
    // Seed from the cached snapshot so a late subscriber shows state instantly.
    final session = async.value ?? service.latest;

    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final phaseColor = _phaseColor(theme, session);

    // Force a dark surface: glass tints and text on this screen are always the
    // dark-theme variants, even when the app theme is 淺色.
    return Theme(
      data: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: theme.seed,
        useMaterial3: true,
      ),
      child: GlassBackground(
        allowVideo: theme.immersive,
        gradientOverride: theme.immersive ? null : phaseGradient(phaseColor),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Keep the phase readable through a video/identity gradient.
            if (theme.immersive)
              AnimatedContainer(
                duration: Motion.base,
                color: phaseColor.withValues(alpha: 0.35),
              ),
            Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _topBar(context, ref, session),
                    Expanded(child: _center(context, session, theme)),
                    _nextUp(context, session),
                    const SizedBox(height: Insets.lg),
                    _controls(context, service, session),
                    const SizedBox(height: Insets.xl),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Close button, preset name, and the whole-workout progress bar + remaining.
  Widget _topBar(BuildContext context, WidgetRef ref, WorkoutSession session) {
    final remaining = remainingTotalSeconds(session);
    final progress = overallProgress(session);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.sm, Insets.lg, 0),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close),
                color: Colors.white,
                onPressed: () => _confirmStop(context, ref),
              ),
              Expanded(
                child: Text(
                  session.presetName,
                  style: AppText.cardTitle.copyWith(color: Colors.white),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: Insets.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.chip),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                const SizedBox(height: Insets.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('已過 ${formatDuration(elapsedSeconds(session))}',
                        style: AppText.meta
                            .copyWith(color: Colors.white.withValues(alpha: 0.75))),
                    Text('剩餘 ${formatDuration(remaining)}',
                        style: AppText.meta
                            .copyWith(color: Colors.white.withValues(alpha: 0.75))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _center(BuildContext context, WorkoutSession session, AppThemeDef theme) {
    if (session.status == SessionStatus.finished) {
      return Center(
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(
              horizontal: Insets.xxl, vertical: Insets.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 88),
              const SizedBox(height: Insets.lg),
              const Text('完成！',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: Insets.sm),
              Text(
                '總時長 ${formatDuration(totalSeconds(session.segments))}',
                style: AppText.meta
                    .copyWith(color: Colors.white.withValues(alpha: 0.8)),
              ),
              const SizedBox(height: Insets.lg),
              SizedBox(
                width: 220,
                child: TimelineStrip(
                    segments: session.segments, phase: theme.phase, height: 8),
              ),
            ],
          ),
        ),
      );
    }

    final seg = session.current;
    final paused = session.status == SessionStatus.paused;
    return Center(
      child: SizedBox(
        width: 300,
        height: 300,
        child: GlassPanel(
          borderRadius: 999,
          padding: EdgeInsets.zero,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(Insets.md),
                  child: CustomPaint(
                    painter: _RingPainter(
                      progress: segmentProgress(session),
                      color: Colors.white,
                      track: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _phaseLabel(seg),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 24),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: Insets.xs),
                  Text(
                    formatDuration(session.remainingSeconds),
                    style: AppText.timerDisplay
                        .copyWith(color: Colors.white, fontSize: 76),
                  ),
                  const SizedBox(height: Insets.xs),
                  if (seg.totalSets > 0)
                    Text(
                      '第 ${seg.setIndex} / ${seg.totalSets} 組',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 18),
                    ),
                  if (paused)
                    Padding(
                      padding: const EdgeInsets.only(top: Insets.sm),
                      child: Text('已暫停',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 18,
                              fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "下一個 · 休息 10s" so you know what's coming without doing the maths.
  Widget _nextUp(BuildContext context, WorkoutSession session) {
    if (session.status == SessionStatus.finished) return const SizedBox.shrink();
    final next = nextSegment(session);
    final text = next == null
        ? '最後一段 · 快結束了'
        : '下一個 · ${_phaseLabel(next)} ${next.seconds}s';
    return GlassSurface(
      level: GlassLevel.surface,
      borderRadius: Radii.chip,
      padding:
          const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.arrow_forward,
              size: 16, color: Colors.white.withValues(alpha: 0.8)),
          const SizedBox(width: Insets.sm),
          Text(text,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
        ],
      ),
    );
  }

  Widget _controls(
      BuildContext context, service, WorkoutSession session) {
    if (session.status == SessionStatus.finished) {
      return FilledButton.icon(
        onPressed: () async {
          await service.stop();
          if (context.mounted) Navigator.of(context).pop();
        },
        icon: const Icon(Icons.done),
        label: const Text('返回'),
      );
    }
    final paused = session.status == SessionStatus.paused;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
      child: GlassPanel(
        borderRadius: Radii.control,
        padding: const EdgeInsets.symmetric(
            vertical: Insets.md, horizontal: Insets.sm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _circleButton(Icons.skip_previous, '上一組', () => service.previous()),
            _circleButton(
              paused ? Icons.play_arrow : Icons.pause,
              paused ? '繼續' : '暫停',
              () => service.pause(),
              large: true,
            ),
            _circleButton(Icons.skip_next, '跳過', () => service.skip()),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, String label, VoidCallback onTap,
      {bool large = false}) {
    final size = large ? 96.0 : 72.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              backgroundColor: Colors.white.withValues(alpha: large ? 0.30 : 0.18),
              padding: EdgeInsets.zero,
            ),
            onPressed: onTap,
            child: Icon(icon, color: Colors.white, size: large ? 48 : 34),
          ),
        ),
        const SizedBox(height: Insets.xs),
        Text(label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
      ],
    );
  }

  Future<void> _confirmStop(BuildContext context, WidgetRef ref) async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('結束這次運動？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('結束')),
        ],
      ),
    );
    if (stop == true) {
      await ref.read(workoutServiceProvider).stop();
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

/// Draws the countdown ring: a full faint track plus a progress arc starting at
/// 12 o'clock.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  static const stroke = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

Color _phaseColor(AppThemeDef theme, WorkoutSession session) {
  final p = theme.phase;
  if (session.status == SessionStatus.finished) return p.finished;
  if (session.status == SessionStatus.paused) return const Color(0xFF37474F);
  switch (session.current.type) {
    case SegmentType.prep:
      return p.prep;
    case SegmentType.work:
      return p.work;
    case SegmentType.rest:
      return p.rest;
  }
}

String _phaseLabel(Segment seg) {
  switch (seg.type) {
    case SegmentType.prep:
      return '預備';
    case SegmentType.work:
      return seg.label;
    case SegmentType.rest:
      return '休息';
  }
}
