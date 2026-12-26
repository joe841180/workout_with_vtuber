import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/design_tokens.dart';
import '../theme/glass_sheet.dart';

/// `運動時間   − [ 30 秒 ] +` — the editor's number input.
///
/// Replaces keyboard entry for durations and counts: tap `+`/`−` to change by
/// [step] (5 for seconds, 1 for counts), hold to repeat with acceleration, or
/// tap the value to type an exact number.
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.step = 5,
    this.min = 0,
    this.max = 3600,
    this.unit = '秒',
    this.compact = false,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int step;
  final int min;
  final int max;
  final String unit;

  /// Label above the controls, for the circuit block cards that show two side by
  /// side. Otherwise label and controls share one line.
  final bool compact;

  void _bump(int delta) {
    final next = (value + delta).clamp(min, max);
    if (next != value) onChanged(next);
  }

  Future<void> _typeValue(BuildContext context) async {
    final result = await showGlassSheet<int>(
      context,
      builder: (_) => _TypeValueSheet(label: label, value: value, unit: unit),
    );
    if (result != null) onChanged(result.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = GlassColors.onGlass(brightness);
    final muted = GlassColors.onGlassMuted(brightness);

    final controls = Row(
      children: [
        _RepeatButton(
          icon: Icons.remove,
          enabled: value > min,
          compact: compact,
          onStep: () => _bump(-step),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _typeValue(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              // Text.rich, unlike RichText, follows the system text size.
              child: Text.rich(
                textAlign: TextAlign.center,
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$value',
                      style: AppText.stepperValue.copyWith(
                        color: fg,
                        fontSize: compact ? 22 : 28,
                      ),
                    ),
                    TextSpan(
                      text: ' $unit',
                      style: AppText.meta.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _RepeatButton(
          icon: Icons.add,
          enabled: value < max,
          compact: compact,
          onStep: () => _bump(step),
        ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.meta.copyWith(color: muted)),
          const SizedBox(height: Insets.xs),
          controls,
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text(label, style: AppText.fieldLabel.copyWith(color: fg)),
        ),
        const SizedBox(width: Insets.sm),
        // Fixed, so the buttons line up across rows and don't move as the
        // number changes under a thumb.
        SizedBox(width: 192, child: controls),
      ],
    );
  }
}

/// Exact entry. The current value is preselected, so typing replaces it.
class _TypeValueSheet extends StatefulWidget {
  const _TypeValueSheet({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final int value;
  final String unit;

  @override
  State<_TypeValueSheet> createState() => _TypeValueSheetState();
}

class _TypeValueSheetState extends State<_TypeValueSheet> {
  late final _controller = TextEditingController(text: '${widget.value}')
    ..selection =
        TextSelection(baseOffset: 0, extentOffset: '${widget.value}'.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() =>
      Navigator.pop(context, int.tryParse(_controller.text.trim()));

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(widget.label),
        const SizedBox(height: Insets.md),
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: AppText.stepperValue,
          decoration: InputDecoration(suffixText: widget.unit),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: Insets.xl),
        SheetActions(
          confirmLabel: '確定',
          onCancel: () => Navigator.pop(context),
          onConfirm: _submit,
        ),
      ],
    );
  }
}

/// A round button that fires once on tap and repeats (accelerating)
/// while held.
class _RepeatButton extends StatefulWidget {
  const _RepeatButton({
    required this.icon,
    required this.onStep,
    required this.enabled,
    required this.compact,
  });

  final IconData icon;
  final VoidCallback onStep;
  final bool enabled;
  final bool compact;

  @override
  State<_RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<_RepeatButton> {
  Timer? _timer;
  int _ticks = 0;

  void _start() {
    if (!widget.enabled) return;
    _ticks = 0;
    _schedule();
  }

  void _schedule() {
    // Speed up the longer the button is held: 250ms -> 120ms -> 60ms.
    final ms = _ticks < 5 ? 250 : (_ticks < 15 ? 120 : 60);
    _timer = Timer(Duration(milliseconds: ms), () {
      if (!widget.enabled) return _stop();
      _ticks++;
      widget.onStep();
      HapticFeedback.selectionClick();
      _schedule();
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final size = widget.compact ? 44.0 : kTouchTarget;
    final fg = GlassColors.onGlass(brightness);
    return GestureDetector(
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Material(
        color: GlassColors.controlFill(brightness),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.enabled
              ? () {
                  widget.onStep();
                  HapticFeedback.selectionClick();
                }
              : null,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              widget.icon,
              size: widget.compact ? 20 : 24,
              color: widget.enabled ? fg : fg.withValues(alpha: 0.3),
            ),
          ),
        ),
      ),
    );
  }
}
