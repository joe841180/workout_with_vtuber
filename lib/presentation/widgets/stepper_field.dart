import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/design_tokens.dart';

/// `−  [ 30 秒 ]  +` — the editor's number input.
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

  /// Tighter layout for the circuit block cards, which show two side by side.
  final bool compact;

  void _bump(int delta) {
    final next = (value + delta).clamp(min, max);
    if (next != value) onChanged(next);
  }

  Future<void> _typeValue(BuildContext context) async {
    final controller = TextEditingController(text: '$value');
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(suffixText: unit),
          onSubmitted: (v) =>
              Navigator.pop(context, int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text.trim())),
            child: const Text('確定'),
          ),
        ],
      ),
    );
    if (result != null) onChanged(result.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = GlassColors.onGlass(brightness);
    final muted = GlassColors.onGlassMuted(brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.meta.copyWith(color: muted)),
        SizedBox(height: compact ? Insets.xs : Insets.sm),
        Row(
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
                child: Center(
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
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
        ),
      ],
    );
  }
}

/// A circular glass button that fires once on tap and repeats (accelerating)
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
    final size = widget.compact ? 40.0 : 48.0;
    final fg = GlassColors.onGlass(brightness);
    return GestureDetector(
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Material(
        color: GlassColors.tint(
            brightness, widget.enabled ? GlassLevel.raised : GlassLevel.surface),
        shape: CircleBorder(
          side: BorderSide(color: GlassColors.border(brightness)),
        ),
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
