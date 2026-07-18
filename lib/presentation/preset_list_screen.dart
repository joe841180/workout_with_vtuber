import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/compile_workout_script.dart';
import '../application/session/session_queries.dart';
import '../domain/workout_preset.dart';
import 'preset_edit_screen.dart';
import 'providers.dart';
import 'running_screen.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass_background.dart';
import 'theme/glass_panel.dart';
import 'theme/theme_picker_screen.dart';
import 'theme/theme_provider.dart';
import 'widgets/timeline_strip.dart';

class PresetListScreen extends ConsumerWidget {
  const PresetListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(presetListProvider);
    final theme = ref.watch(currentThemeProvider);

    return GlassScaffold(
      title: '健身計時',
      actions: [
        IconButton(
          icon: const Icon(Icons.palette_outlined),
          tooltip: '主題',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ThemePickerScreen()),
          ),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('新增設定'),
      ),
      body: presets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('載入失敗：$e')),
        data: (list) {
          if (list.isEmpty) return const _EmptyState();
          return ReorderableListView.builder(
            padding: EdgeInsets.fromLTRB(
              Insets.lg,
              MediaQuery.of(context).padding.top + kToolbarHeight + Insets.sm,
              Insets.lg,
              96,
            ),
            buildDefaultDragHandles: false,
            itemCount: list.length,
            onReorder: (oldIndex, newIndex) =>
                ref.read(presetListProvider.notifier).reorder(oldIndex, newIndex),
            itemBuilder: (context, index) {
              final preset = list[index];
              return _PresetCard(
                key: ValueKey(preset.id),
                index: index,
                preset: preset,
                phase: theme.phase,
                onStart: () => _start(context, ref, preset),
                onEdit: () => _openEditor(context, ref, preset),
                onDuplicate: () =>
                    ref.read(presetListProvider.notifier).duplicate(preset.id),
                onDelete: () => _confirmDelete(context, ref, preset),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _start(
      BuildContext context, WidgetRef ref, WorkoutPreset preset) async {
    final ok = await startWorkoutFromPreset(ref, preset);
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('需要通知權限才能在背景顯示計時狀態')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RunningScreen()),
    );
  }

  void _openEditor(BuildContext context, WidgetRef ref, WorkoutPreset? preset) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PresetEditScreen(preset: preset)),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, WorkoutPreset preset) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('刪除「${preset.name}」？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(presetListProvider.notifier).delete(preset.id);
    }
  }
}

/// A preset row. Uses [GlassSurface] (translucent fill, no BackdropFilter) —
/// blurring every row of a scrolling list is too expensive.
class _PresetCard extends StatelessWidget {
  const _PresetCard({
    super.key,
    required this.index,
    required this.preset,
    required this.phase,
    required this.onStart,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final int index;
  final WorkoutPreset preset;
  final PhaseColors phase;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = GlassColors.onGlass(brightness);
    final muted = GlassColors.onGlassMuted(brightness);
    final segments = compileWorkout(preset);

    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: GlassSurface(
        onTap: onStart,
        padding: const EdgeInsets.all(Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ModeChip(mode: preset.mode),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Text(
                    preset.name,
                    style: AppText.cardTitle.copyWith(color: fg),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert, color: muted),
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit();
                        break;
                      case 'duplicate':
                        onDuplicate();
                        break;
                      case 'delete':
                        onDelete();
                        break;
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('編輯')),
                    PopupMenuItem(value: 'duplicate', child: Text('複製')),
                    PopupMenuItem(value: 'delete', child: Text('刪除')),
                  ],
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: Icon(Icons.drag_handle, color: muted),
                ),
              ],
            ),
            const SizedBox(height: Insets.sm),
            Row(
              children: [
                Icon(Icons.schedule, size: 15, color: muted),
                const SizedBox(width: Insets.xs),
                Text(
                  '共 ${formatDuration(presetTotalSeconds(preset))}',
                  style: AppText.meta
                      .copyWith(color: fg, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Text(
                    '· ${_detail(preset)}',
                    style: AppText.meta.copyWith(color: muted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Insets.md),
            TimelineStrip(segments: segments, phase: phase),
          ],
        ),
      ),
    );
  }

  static String _detail(WorkoutPreset p) {
    switch (p.mode) {
      case WorkoutMode.simple:
        return '運動 ${p.workSeconds}s / 休息 ${p.restSeconds}s · ${p.sets} 組';
      case WorkoutMode.circuit:
        final repeat = p.repeat > 1 ? ' · 循環 ${p.repeat} 次' : '';
        return '${p.blocks.length} 個區塊$repeat';
    }
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.mode});

  final WorkoutMode mode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final simple = mode == WorkoutMode.simple;
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: Insets.xs),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(simple ? Icons.repeat : Icons.repeat_on,
              size: 14, color: scheme.primary),
          const SizedBox(width: Insets.xs),
          Text(
            simple ? '單一' : '循環',
            style: AppText.meta
                .copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = GlassColors.onGlass(brightness);
    final muted = GlassColors.onGlassMuted(brightness);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: GlassPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_outlined, size: 64, color: muted),
              const SizedBox(height: Insets.md),
              Text('還沒有任何設定', style: AppText.cardTitle.copyWith(color: fg)),
              const SizedBox(height: Insets.xs),
              Text('點右下角「新增設定」建立第一個',
                  style: AppText.meta.copyWith(color: muted)),
            ],
          ),
        ),
      ),
    );
  }
}
