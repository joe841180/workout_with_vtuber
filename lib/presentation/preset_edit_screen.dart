import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session/compile_workout_script.dart';
import '../application/session/session_queries.dart';
import '../domain/interval_block.dart';
import '../domain/workout_preset.dart';
import 'providers.dart';
import 'theme/app_theme.dart';
import 'theme/design_tokens.dart';
import 'theme/glass.dart';
import 'theme/glass_background.dart';
import 'theme/glass_sheet.dart';
import 'theme/theme_provider.dart';
import 'widgets/stepper_field.dart';
import 'widgets/timeline_strip.dart';

/// Create (preset == null) or edit an existing preset.
///
/// All numbers are entered with [StepperField] (+/- in 5s steps for durations,
/// 1 for counts) rather than the keyboard. The total duration and work/rest
/// timeline stay docked at the bottom next to 儲存, so they are visible while you
/// adjust. Leaving with unsaved changes asks first.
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

  /// Snapshot of the draft as opened, to detect unsaved changes.
  late final String _original;

  bool get _isEditing => widget.preset != null;

  bool get _dirty => _fingerprint() != _original;

  String _fingerprint() => jsonEncode([_nameCtrl.text, _draft().toJson()]);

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
        _addBlock(b.name, work: b.workSeconds, rest: b.restSeconds);
      }
    }
    if (_blocks.isEmpty) _addBlock('動作 1');
    _original = _fingerprint();
    // Unsaved-changes tracking depends on the text, so rebuild when it changes.
    _nameCtrl.addListener(_refresh);
  }

  void _addBlock(String name, {int work = 30, int rest = 15}) {
    final block = _BlockEditor(name: name, work: work, rest: rest);
    block.nameCtrl.addListener(_refresh);
    _blocks.add(block);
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

  /// Used when the name is left blank, so naming a workout is optional.
  String get _autoName => _mode == WorkoutMode.simple
      ? '運動 ${_work}s × $_sets 組'
      : '循環 ${_blocks.length} 個動作';

  /// The preset as currently edited — used for both the live preview and save.
  WorkoutPreset _draft() {
    final name = _nameCtrl.text.trim();
    return WorkoutPreset(
      id: widget.preset?.id ?? '',
      name: name.isEmpty ? _autoName : name,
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
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: GlassScaffold(
        title: _isEditing ? '編輯設定' : '新增設定',
        dock: _saveDock(theme),
        bodyBuilder: (context, padding) => ListView(
          padding: padding,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _namePanel(),
            const SizedBox(height: Insets.md),
            _modePanel(),
            const SizedBox(height: Insets.md),
            if (_mode == WorkoutMode.simple) _simplePanel() else _circuitPanel(),
            const SizedBox(height: Insets.md),
            _prepPanel(),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final navigator = Navigator.of(context);
    final discard = await confirmSheet(
      context,
      title: '放棄這次的修改？',
      confirmLabel: '放棄',
      cancelLabel: '繼續編輯',
    );
    if (discard && mounted) navigator.pop();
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
    return ContentCard(
      child: TextField(
        controller: _nameCtrl,
        style: AppText.cardTitle.copyWith(color: fg),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: '名稱（可留空）',
          hintText: _autoName,
          hintStyle: TextStyle(color: fg.withValues(alpha: 0.45)),
          floatingLabelBehavior: FloatingLabelBehavior.always,
          border: InputBorder.none,
          labelStyle: TextStyle(
              color: GlassColors.onGlassMuted(Theme.of(context).brightness)),
        ),
      ),
    );
  }

  Widget _modePanel() {
    return ContentCard(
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
    return ContentCard(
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
    return ContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('動作'),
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
          // Below the list, where the new row appears. It copies the previous
          // row's times, since most circuits repeat them.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(kTouchTarget)),
              onPressed: () => setState(() => _addBlock(
                    '動作 ${_blocks.length + 1}',
                    work: _blocks.last.work,
                    rest: _blocks.last.rest,
                  )),
              icon: const Icon(Icons.add),
              label: const Text('新增動作'),
            ),
          ),
          const SizedBox(height: Insets.xl),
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
    final scheme = Theme.of(context).colorScheme;
    final fg = GlassColors.onGlass(scheme.brightness);
    return Padding(
      key: ObjectKey(b),
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Container(
        padding: const EdgeInsets.all(Insets.md),
        decoration: BoxDecoration(
          color: scheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(Insets.lg),
        ),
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
                // Wide enough that one row's + isn't hit instead of the next −.
                const SizedBox(width: Insets.xl),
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
    return ContentCard(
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

  /// Always-visible result of what is being edited — total time and the
  /// work/rest rhythm, recomputed on every change — plus the save button.
  Widget _saveDock(AppThemeDef theme) {
    final segments = compileWorkout(_draft());
    final brightness = Theme.of(context).brightness;
    return Glass(
      padding: const EdgeInsets.fromLTRB(
          Insets.lg, Insets.md, Insets.md, Insets.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '共 ${formatDuration(totalSeconds(segments))}',
                  style: AppText.stepperValue.copyWith(
                      fontSize: 22, color: GlassColors.onGlass(brightness)),
                ),
                const SizedBox(height: Insets.sm),
                TimelineStrip(segments: segments, phase: theme.phase),
                const SizedBox(height: Insets.sm),
                TimelineLegend(phase: theme.phase, showPrep: _prep > 0),
              ],
            ),
          ),
          const SizedBox(width: Insets.lg),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 56)),
            onPressed: _save,
            child: const Text('儲存', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final notifier = ref.read(presetListProvider.notifier);
    try {
      final preset = _draft();
      if (_isEditing) {
        await notifier.save(preset);
      } else {
        await notifier.create(preset);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      final reason = e is ArgumentError ? e.message : e;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('儲存失敗：$reason')));
    }
  }
}
