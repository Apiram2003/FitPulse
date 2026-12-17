import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import 'app_button.dart';

class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
  }) : assert((actionLabel == null) == (onAction == null));
  final IconData icon;
  final String title;
  final String? description, actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: AppDimensions.space32),
      const SizedBox(height: AppDimensions.space8),
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge,
        textAlign: TextAlign.center,
      ),
      if (description != null) Text(description!, textAlign: TextAlign.center),
      if (onAction != null) ...[
        const SizedBox(height: AppDimensions.space12),
        AppButton(label: actionLabel!, onPressed: onAction),
      ],
    ],
  );
}
