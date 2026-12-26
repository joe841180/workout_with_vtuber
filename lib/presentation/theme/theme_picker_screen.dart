import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/preset/default_presets.dart';
import '../../application/session/compile_workout_script.dart';
import '../../domain/segment.dart';
import '../widgets/rhythm_bars.dart';
import 'app_theme.dart';
import 'design_tokens.dart';
import 'glass_background.dart';
import 'theme_provider.dart';

/// Theme chooser presented as large cards, grouped by category. Locked (VTuber)
/// themes are shown but not selectable until their assets are added.
class ThemePickerScreen extends ConsumerWidget {
  const ThemePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedThemeIdProvider);
    final muted = GlassColors.onGlassMuted(Theme.of(context).brightness);

    final sample = compileWorkout(defaultPresets().first);

    // Preserve registry order while grouping.
    final categories = <String, List<AppThemeDef>>{};
    for (final t in themeRegistry) {
      categories.putIfAbsent(t.category, () => []).add(t);
    }

    return GlassScaffold(
      title: '主題',
      bodyBuilder: (context, padding) => ListView(
        padding: padding,
        children: [
          for (final entry in categories.entries) ...[
            Padding(
              padding: const EdgeInsets.only(
                  bottom: Insets.md, top: Insets.sm, left: Insets.xs),
              child: Text(entry.key,
                  style: AppText.sectionTitle.copyWith(color: muted)),
            ),
            for (final theme in entry.value)
              _ThemeCard(
                theme: theme,
                sample: sample,
                selected: theme.id == selectedId,
                onTap: theme.locked
                    ? null
                    : () => ref
                        .read(selectedThemeIdProvider.notifier)
                        .select(theme.id),
              ),
          ],
        ],
      ),
    );
  }
}

/// A preview painted in the theme's own colors: its backdrop, its text and the
/// rhythm of a sample workout in its accent.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.theme,
    required this.sample,
    required this.selected,
    required this.onTap,
  });

  final AppThemeDef theme;
  final List<Segment> sample;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = Theme.of(context);
    final image = theme.cardImage;
    final radius = BorderRadius.circular(Radii.card);
    // Leaves room for the badge above the name at any text size.
    final height = 64 +
        MediaQuery.textScalerOf(context).scale(56) +
        (image == null ? 0 : 56);

    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Theme(
        data: theme.toThemeData(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Ink(
              height: height,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  colors: theme.backgroundGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                image: image == null
                    ? null
                    : DecorationImage(
                        image: AssetImage(image), fit: BoxFit.cover),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Scrim so the name stays legible on the artwork.
                    if (image != null)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.3, 1],
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Insets.lg),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  theme.name,
                                  style: AppText.screenTitle.copyWith(
                                      color: GlassColors.onGlass(
                                          theme.brightness)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _PhaseDots(phase: theme.phase),
                            ],
                          ),
                          // Artwork is preview enough; bars would cover it.
                          if (image == null) ...[
                            const SizedBox(height: Insets.sm),
                            RhythmBars(segments: sample, height: 28),
                          ] else
                            const SizedBox(height: Insets.lg),
                        ],
                      ),
                    ),
                    if (theme.locked)
                      ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
                    // The edge belongs to the picker, so it uses the app's colors.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: selected
                              ? app.colorScheme.primary
                              : GlassColors.cardEdge(app.brightness),
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                    ),
                    if (selected || theme.locked)
                      Positioned(
                        top: Insets.md,
                        right: Insets.md,
                        child: selected
                            ? _Badge(
                                icon: Icons.check_circle,
                                label: '使用中',
                                color: app.colorScheme.primary,
                                foreground: app.colorScheme.onPrimary,
                              )
                            : const _Badge(
                                icon: Icons.lock,
                                label: '即將推出',
                                color: Colors.black54,
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny preview of the theme's phase colours (預備 / 運動 / 休息).
class _PhaseDots extends StatelessWidget {
  const _PhaseDots({required this.phase});

  final PhaseColors phase;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final c in [phase.prep, phase.work, phase.rest])
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(left: Insets.xs),
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white70, width: 1),
            ),
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.label,
    required this.color,
    this.foreground = Colors.white,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: foreground, size: 18),
          const SizedBox(width: Insets.sm),
          Text(label, style: TextStyle(color: foreground)),
        ],
      ),
    );
  }
}
