import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/compile_workout_script.dart';
import '../application/session/session_queries.dart';
import '../domain/interval_block.dart';
import '../domain/workout_preset.dart';
import 'providers.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass_background.dart';
import 'theme/glass_panel.dart';
import 'theme/theme_provider.dart';
import 'widgets/stepper_field.dart';
import 'widgets/timeline_strip.dart';

/// Create (preset == null) or edit an existing preset.
///
/// All numbers are entered with [StepperField] (+/- in 5s steps for durations,
/// 1 for counts) rather than the keyboard, and a live preview shows the total
/// duration and work/rest timeline as you adjust.
class PresetEditScreen extends ConsumerStatefulWidget {
  const PresetEditScreen({super.key, this.preset});

  final WorkoutPreset? preset;

  @override
  ConsumerState<PresetEditScreen> createState() => _PresetEditScreenState();
}

/// Mutable editing state for one circuit block. Only the name needs a
/// controller now that durations are steppers.
class _BlockEditor {
  _BlockEditor({String name = '', this.work = 30, this.rest = 15})
      : nameCtrl = TextEditingController(text: name);

  final TextEditingController nameCtrl;
  int work;
  int rest;

  void dispose() => nameCtrl.dispose();
}

class _PresetEditScreenState extends ConsumerState<PresetEditScreen> {
  late final TextEditingController _nameCtrl;
  late WorkoutMode _mode;

  late int _prep;
  late int _work;
  late int _rest;
  late int _sets;
  late int _repeat;
  final List<_BlockEditor> _blocks = [];

  bool get _isEditing => widget.preset != null;

  @override
  void initState() {
    super.initState();
    final p = widget.preset;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _mode = p?.mode ?? WorkoutMode.simple;
    _prep = p?.prepSeconds ?? 5;
    _work = p?.workSeconds ?? 30;
    _rest = p?.restSeconds ?? 15;
    _sets = p?.sets ?? 8;
    _repeat = p?.repeat ?? 1;
    if (p != null && p.mode == WorkoutMode.circuit) {
      for (final b in p.blocks) {
        _blocks.add(_BlockEditor(
            name: b.name, work: b.workSeconds, rest: b.restSeconds));
      }
    }
    if (_blocks.isEmpty) _blocks.add(_BlockEditor(name: '動作 1'));
    // The preview labels use the name, so refresh when it changes.
    _nameCtrl.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _nameCtrl.removeListener(_refresh);
    _nameCtrl.dispose();
    for (final b in _blocks) {
      b.dispose();
    }
    super.dispose();
  }

  /// The preset as currently edited — used for both the live preview and save.
  WorkoutPreset _draft() {
    final name = _nameCtrl.text.trim();
    return WorkoutPreset(
      id: widget.preset?.id ?? '',
      name: name.isEmpty ? '未命名' : name,
      mode: _mode,
      prepSeconds: _prep,
      workSeconds: _work,
      restSeconds: _rest,
      sets: _sets,
      repeat: _repeat,
      blocks: _mode == WorkoutMode.circuit
          ? [
              for (final b in _blocks)
                IntervalBlock(
                  name: b.nameCtrl.text.trim().isEmpty
                      ? '動作'
                      : b.nameCtrl.text.trim(),
                  workSeconds: b.work,
                  restSeconds: b.rest,
                ),
            ]
          : const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(currentThemeProvider);
    return GlassScaffold(
      title: _isEditing ? '編輯設定' : '新增設定',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: Insets.sm),
          child: FilledButton(onPressed: _save, child: const Text('儲存')),
        ),
      ],
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.lg,
          MediaQuery.of(context).padding.top + kToolbarHeight + Insets.sm,
          Insets.lg,
          Insets.xxl,
        ),
        children: [
          _namePanel(),
          const SizedBox(height: Insets.md),
          _modePanel(),
          const SizedBox(height: Insets.md),
          if (_mode == WorkoutMode.simple) _simplePanel() else _circuitPanel(),
          const SizedBox(height: Insets.md),
          _prepPanel(),
          const SizedBox(height: Insets.md),
          _previewPanel(theme),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    final muted = GlassColors.onGlassMuted(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Text(text, style: AppText.sectionTitle.copyWith(color: muted)),
    );
  }

  Widget _namePanel() {
    final fg = GlassColors.onGlass(Theme.of(context).brightness);
    return GlassPanel(
      padding: const EdgeInsets.all(Insets.lg),
      child: TextField(
        controller: _nameCtrl,
        style: AppText.cardTitle.copyWith(color: fg),
        decoration: InputDecoration(
          labelText: '名稱',
          border: InputBorder.none,
          labelStyle: TextStyle(
              color: GlassColors.onGlassMuted(Theme.of(context).brightness)),
        ),
      ),
    );
  }

  Widget _modePanel() {
    return GlassPanel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('模式'),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<WorkoutMode>(
              segments: const [
                ButtonSegment(
                    value: WorkoutMode.simple,
                    label: Text('單一動作'),
                    icon: Icon(Icons.repeat)),
                ButtonSegment(
                    value: WorkoutMode.circuit,
                    label: Text('循環'),
                    icon: Icon(Icons.repeat_on)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
          ),
        ],
      ),
    );
  }

  Widget _simplePanel() {
    return GlassPanel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('時間'),
          StepperField(
            label: '運動時間',
            value: _work,
            step: 5,
            min: 5,
            max: 3600,
            onChanged: (v) => setState(() => _work = v),
          ),
          const SizedBox(height: Insets.lg),
          StepperField(
            label: '組間休息',
            value: _rest,
            step: 5,
            min: 0,
            max: 3600,
            onChanged: (v) => setState(() => _rest = v),
          ),
          const SizedBox(height: Insets.lg),
          StepperField(
            label: '組數',
            value: _sets,
            step: 1,
            min: 1,
            max: 99,
            unit: '組',
            onChanged: (v) => setState(() => _sets = v),
          ),
        ],
      ),
    );
  }

  Widget _circuitPanel() {
    return GlassPanel(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionTitle('區塊'),
              TextButton.icon(
                onPressed: () => setState(() =>
                    _blocks.add(_BlockEditor(name: '動作 ${_blocks.length + 1}'))),
                icon: const Icon(Icons.add),
                label: const Text('新增區塊'),
              ),
            ],
          ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorder: (oldIndex, newIndex) => setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              _blocks.insert(newIndex, _blocks.removeAt(oldIndex));
            }),
            children: [
              for (var i = 0; i < _blocks.length; i++) _blockCard(i),
            ],
          ),
          const SizedBox(height: Insets.lg),
          StepperField(
            label: '整套循環重複次數',
            value: _repeat,
            step: 1,
            min: 1,
            max: 99,
            unit: '次',
            onChanged: (v) => setState(() => _repeat = v),
          ),
        ],
      ),
    );
  }

  Widget _blockCard(int i) {
    final b = _blocks[i];
    final fg = GlassColors.onGlass(Theme.of(context).brightness);
    return Padding(
      key: ObjectKey(b),
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: GlassSurface(
        level: GlassLevel.surface,
        padding: const EdgeInsets.all(Insets.md),
        child: Column(
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.only(right: Insets.sm),
                    child: Icon(Icons.drag_handle, color: fg),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: b.nameCtrl,
                    style: TextStyle(color: fg),
                    decoration: InputDecoration(
                      labelText: '動作名稱',
                      border: InputBorder.none,
                      labelStyle: TextStyle(
                          color: GlassColors.onGlassMuted(
                              Theme.of(context).brightness)),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _blocks.length > 1
                      ? () => setState(() => _blocks.removeAt(i).dispose())
                      : null,
                  icon: const Icon(Icons.delete_outline),
                  color: fg,
                ),
              ],
            ),
            const SizedBox(height: Insets.sm),
            Row(
              children: [
                Expanded(
                  child: StepperField(
                    label: '運動',
                    value: b.work,
                    step: 5,
                    min: 5,
                    compact: true,
                    onChanged: (v) => setState(() => b.work = v),
                  ),
                ),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: StepperField(
                    label: '休息',
                    value: b.rest,
                    step: 5,
                    min: 0,
                    compact: true,
                    onChanged: (v) => setState(() => b.rest = v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _prepPanel() {
    return GlassPanel(
      padding: const EdgeInsets.all(Insets.lg),
      child: StepperField(
        label: '開始前預備倒數',
        value: _prep,
        step: 5,
        min: 0,
        max: 60,
        onChanged: (v) => setState(() => _prep = v),
      ),
    );
  }

  /// Live preview: total time + the work/rest rhythm, recomputed from the draft
  /// on every stepper change.
  Widget _previewPanel(AppThemeDef theme) {
    final segments = compileWorkout(_draft());
    final total = totalSeconds(segments);
    final fg = GlassColors.onGlass(Theme.of(context).brightness);
    final muted = GlassColors.onGlassMuted(Theme.of(context).brightness);

    return GlassPanel(
      level: GlassLevel.raised,
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('預覽', style: AppText.sectionTitle.copyWith(color: muted)),
              Text(
                '共 ${formatDuration(total)}',
                style: AppText.stepperValue.copyWith(color: fg),
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          TimelineStrip(segments: segments, phase: theme.phase, height: 10),
          const SizedBox(height: Insets.sm),
          Text('${segments.length} 個時段',
              style: AppText.meta.copyWith(color: muted)),
          const SizedBox(height: Insets.md),
          TimelineLegend(phase: theme.phase, showPrep: _prep > 0),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final notifier = ref.read(presetListProvider.notifier);
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('名稱不可空白')));
      return;
    }
    try {
      final preset = _draft();
      if (_isEditing) {
        await notifier.save(preset);
      } else {
        await notifier.create(preset);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${e.message}')));
    }
  }
}
