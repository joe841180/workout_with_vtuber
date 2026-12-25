import 'package:flutter/material.dart';

import 'design_tokens.dart';
import 'glass.dart';

/// Shows [builder] in a floating glass sheet at the bottom of the screen, where
/// a thumb can reach it. Replaces centred dialogs throughout the app.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (context) => Padding(
      // Ride above the keyboard when the sheet contains an input.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.all(Insets.lg),
        child: SizedBox(
          width: double.infinity,
          child: Glass(
            blur: 10,
            tintOpacity: GlassColors.sheetOpacity(Theme.of(context).brightness),
            padding: const EdgeInsets.all(Insets.xl),
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );
}

/// Asks a yes/no question. Returns true only when the user confirms.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = '取消',
}) async {
  final confirmed = await showGlassSheet<bool>(
    context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(title),
        if (message != null) ...[
          const SizedBox(height: Insets.sm),
          Text(
            message,
            style: TextStyle(
                color: GlassColors.onGlassMuted(Theme.of(context).brightness)),
          ),
        ],
        const SizedBox(height: Insets.xl),
        SheetActions(
          cancelLabel: cancelLabel,
          confirmLabel: confirmLabel,
          onCancel: () => Navigator.pop(context, false),
          onConfirm: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppText.screenTitle.copyWith(
            color: GlassColors.onGlass(Theme.of(context).brightness)),
      );
}

/// Two equal, thumb-sized buttons.
class SheetActions extends StatelessWidget {
  const SheetActions({
    super.key,
    this.cancelLabel = '取消',
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(52);
    return Row(
      children: [
        Expanded(
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: size),
            onPressed: onCancel,
            child: Text(cancelLabel),
          ),
        ),
        const SizedBox(width: Insets.md),
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: size),
            onPressed: onConfirm,
            child: Text(confirmLabel),
          ),
        ),
      ],
    );
  }
}
