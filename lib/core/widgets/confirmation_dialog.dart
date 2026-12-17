import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import 'app_button.dart';

class ConfirmationDialog extends StatelessWidget {
  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.destructive = false,
  });
  final String title, message, confirmLabel, cancelLabel;
  final bool destructive;
  Future<bool> show(BuildContext context) async =>
      await showDialog<bool>(context: context, builder: (_) => this) ?? false;
  @override
  Widget build(BuildContext context) => Dialog(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.sectionGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (destructive)
            Icon(
              Icons.warning_amber,
              semanticLabel: 'Destructive action',
              color: Theme.of(context).colorScheme.error,
            ),
          Semantics(
            namesRoute: true,
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Text(message),
          const SizedBox(height: AppDimensions.sectionGap),
          AppButton(
            label: cancelLabel,
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            label: confirmLabel,
            variant: destructive
                ? AppButtonVariant.destructive
                : AppButtonVariant.primary,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ),
  );
}
