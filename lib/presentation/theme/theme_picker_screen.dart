import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

    // Preserve registry order while grouping.
    final categories = <String, List<AppThemeDef>>{};
    for (final t in themeRegistry) {
      categories.putIfAbsent(t.category, () => []).add(t);
    }

    return GlassScaffold(
      title: '主題',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.lg,
          MediaQuery.of(context).padding.top + kToolbarHeight + Insets.sm,
          Insets.lg,
          Insets.xxl,
        ),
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

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AppThemeDef theme;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.lg),
      child: AnimatedContainer(
        duration: Motion.fast,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.panel),
          // Selected cards get a soft glow instead of a hard border.
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.55),
                    blurRadius: 18,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.panel),
            onTap: onTap,
            child: Ink(
              height: 168,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.panel),
                gradient: LinearGradient(
                  colors: theme.gradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                image: theme.cardImage != null
                    ? DecorationImage(
                        image: AssetImage(theme.cardImage!), fit: BoxFit.cover)
                    : null,
                border: Border.all(
                  color: selected ? scheme.primary : Colors.white24,
                  width: selected ? 3 : 1,
                ),
              ),
              child: Stack(
                children: [
                  // Scrim so the name stays legible on any gradient/image.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Radii.panel),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.5),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: Insets.lg,
                    bottom: Insets.lg,
                    right: Insets.lg,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            theme.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _PhaseDots(phase: theme.phase),
                      ],
                    ),
                  ),
                  if (selected)
                    Positioned(
                      top: Insets.md,
                      right: Insets.md,
                      child: _Badge(
                        icon: Icons.check_circle,
                        label: '使用中',
                        color: scheme.primary,
                      ),
                    ),
                  if (theme.locked)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.panel),
                          color: Colors.black.withValues(alpha: 0.45),
                        ),
                        child: const Center(
                          child: _Badge(
                            icon: Icons.lock,
                            label: '即將推出',
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ),
                ],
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
  const _Badge({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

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
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: Insets.sm),
          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}
