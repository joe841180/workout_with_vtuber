import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/compile_workout_script.dart';
import '../application/session/session_queries.dart';
import '../domain/workout_preset.dart';
import '../domain/workout_session.dart';
import 'preset_edit_screen.dart';
import 'providers.dart';
import 'running_screen.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass.dart';
import 'theme/glass_background.dart';
import 'theme/glass_sheet.dart';
import 'theme/theme_picker_screen.dart';
import 'theme/theme_provider.dart';
import 'widgets/active_session_bar.dart';
import 'widgets/timeline_strip.dart';

class PresetListScreen extends ConsumerStatefulWidget {
  const PresetListScreen({super.key});

  @override
  ConsumerState<PresetListScreen> createState() => _PresetListScreenState();
}

class _PresetListScreenState extends ConsumerState<PresetListScreen> {
  /// Starting is async (permission prompt, service start); ignore extra taps
  /// meanwhile so the running screen isn't pushed twice.
  bool _starting = false;

  @override
  Widget build(BuildContext context) {
    final presets = ref.watch(presetListProvider);
    final theme = ref.watch(currentThemeProvider);
    final active = ref.watch(activeSessionProvider);

    return GlassScaffold(
      title: '健身計時',
      actions: [
        IconButton(
          icon: const Icon(Icons.palette_outlined),
          color: GlassColors.onGlass(theme.brightness),
          tooltip: '主題',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ThemePickerScreen()),
          ),
        ),
      ],
      action: GlassActionButton(
        icon: Icons.add,
        label: '新增設定',
        onPressed: () => _openEditor(null),
      ),
      dock: active == null
          ? null
          : ActiveSessionBar(
              session: active,
              phase: theme.phase,
              onOpen: _openRunning,
            ),
      bodyBuilder: (context, padding) => presets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('載入失敗：$e')),
        data: (list) {
          if (list.isEmpty) return const _EmptyState();
          return ReorderableListView.builder(
            padding: padding,
            buildDefaultDragHandles: false,
            proxyDecorator: _liftCard,
            itemCount: list.length,
            onReorder: (oldIndex, newIndex) => _guard(() => ref
                .read(presetListProvider.notifier)
                .reorder(oldIndex, newIndex)),
            itemBuilder: (context, index) {
              final preset = list[index];
              // Hold anywhere on the card to drag it.
              return ReorderableDelayedDragStartListener(
                key: ValueKey(preset.id),
                index: index,
                child: _PresetCard(
                  preset: preset,
                  phase: theme.phase,
                  onStart: () => _start(preset),
                  onEdit: () => _openEditor(preset),
                  onDuplicate: () => _guard(() => ref
                      .read(presetListProvider.notifier)
                      .duplicate(preset.id)),
                  onDelete: () => _delete(preset, index),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static Widget _liftCard(Widget child, int index, Animation<double> animation) =>
      ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.03).animate(animation),
        child: Material(type: MaterialType.transparency, child: child),
      );

  Future<void> _start(WorkoutPreset preset) async {
    if (_starting) return;
    _starting = true;
    try {
      final active = ref.read(activeSessionProvider);
      if (active != null && active.status != SessionStatus.finished) {
        if (active.presetId == preset.id) {
          _openRunning();
          return;
        }
        final replace = await confirmSheet(
          context,
          title: '已經有訓練在進行',
          message: '開始「${preset.name}」會結束目前的「${active.presetName}」。',
          confirmLabel: '結束並開始',
        );
        if (!replace) return;
      }
      final canNotify = await startWorkoutFromPreset(ref, preset);
      if (!mounted) return;
      _openRunning();
      if (!canNotify) _toast('未開啟通知權限：計時照常進行，但通知列不會有控制鈕');
    } catch (e) {
      _toast('無法開始：$e');
    } finally {
      _starting = false;
    }
  }

  void _openRunning() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const RunningScreen()),
      );

  void _openEditor(WorkoutPreset? preset) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PresetEditScreen(preset: preset)),
      );

  /// Deletes right away and offers undo, instead of asking first.
  Future<void> _delete(WorkoutPreset preset, int index) => _guard(() async {
        final notifier = ref.read(presetListProvider.notifier);
        await notifier.delete(preset.id);
        _toast(
          '已刪除「${preset.name}」',
          action: SnackBarAction(
            label: '復原',
            onPressed: () => _guard(() => notifier.restore(preset, index)),
          ),
        );
      });

  Future<void> _guard(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      _toast('儲存失敗：$e');
      ref.invalidate(presetListProvider); // show what is really stored
    }
  }

  void _toast(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(message),
        action: action,
        // A bar with an action stays forever by default.
        persist: false,
      ));
  }
}

/// A preset row: tap to edit, ▶ to start, hold to reorder.
class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.preset,
    required this.phase,
    required this.onStart,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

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

    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: ContentCard(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preset.name,
                        style: AppText.cardTitle.copyWith(color: fg),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: Insets.xs),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: formatDuration(presetTotalSeconds(preset)),
                            style: TextStyle(
                                color: fg, fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: '  ${_detail(preset)}'),
                        ]),
                        style: AppText.meta.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<VoidCallback>(
                  icon: Icon(Icons.more_vert, color: muted),
                  tooltip: '更多',
                  onSelected: (run) => run(),
                  itemBuilder: (context) => [
                    PopupMenuItem(value: onEdit, child: const Text('編輯')),
                    PopupMenuItem(value: onDuplicate, child: const Text('複製')),
                    PopupMenuItem(value: onDelete, child: const Text('刪除')),
                  ],
                ),
                const SizedBox(width: Insets.xs),
                IconButton.filled(
                  onPressed: onStart,
                  tooltip: '開始 ${preset.name}',
                  constraints:
                      const BoxConstraints.tightFor(width: 56, height: 56),
                  iconSize: 32,
                  icon: const Icon(Icons.play_arrow),
                ),
              ],
            ),
            const SizedBox(height: Insets.md),
            TimelineStrip(segments: compileWorkout(preset), phase: phase),
          ],
        ),
      ),
    );
  }

  static String _detail(WorkoutPreset p) => switch (p.mode) {
        WorkoutMode.simple =>
          '運動 ${p.workSeconds}s · 休息 ${p.restSeconds}s · ${p.sets} 組',
        WorkoutMode.circuit => '循環 ${p.blocks.length} 個動作 · ${p.repeat} 輪',
      };
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = GlassColors.onGlassMuted(brightness);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 64, color: muted),
          const SizedBox(height: Insets.md),
          Text('還沒有任何設定',
              style: AppText.cardTitle
                  .copyWith(color: GlassColors.onGlass(brightness))),
          const SizedBox(height: Insets.xs),
          Text('點右下角「新增設定」建立第一個',
              style: AppText.meta.copyWith(color: muted)),
        ],
      ),
    );
  }
}
