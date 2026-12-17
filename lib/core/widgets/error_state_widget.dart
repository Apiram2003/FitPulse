import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import 'app_button.dart';

/// Supply user-facing copy only. Never pass exception details.
class ErrorStateWidget extends StatelessWidget {
  const ErrorStateWidget({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
  });
  final String title;
  final String? message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.error_outline,
          semanticLabel: 'Error',
          color: Theme.of(context).colorScheme.error,
          size: AppDimensions.space32,
        ),
        const SizedBox(height: AppDimensions.space8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (message != null) Text(message!, textAlign: TextAlign.center),
        if (onRetry != null) ...[
          const SizedBox(height: AppDimensions.space12),
          AppButton(label: 'Retry', onPressed: onRetry, icon: Icons.refresh),
        ],
      ],
    ),
  );
}
