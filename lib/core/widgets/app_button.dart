import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import '../theme/app_typography.dart';

enum AppButtonVariant { primary, outlined, text, destructive }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.fullWidth = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool loading, fullWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final destructive = variant == AppButtonVariant.destructive;
    final action = loading ? null : onPressed;
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
        Size.square(AppDimensions.minButtonHeight),
      ),
      textStyle: WidgetStatePropertyAll(
        AppTypography.body.copyWith(fontWeight: AppTypography.semiBold),
      ),
      backgroundColor: destructive && action != null
          ? WidgetStatePropertyAll(scheme.error)
          : null,
      foregroundColor: loading
          ? WidgetStatePropertyAll(scheme.onSurface)
          : destructive && action != null
          ? WidgetStatePropertyAll(scheme.onError)
          : null,
    );
    final content = Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppDimensions.iconGap,
      children: [
        if (loading)
          SizedBox.square(
            dimension: AppDimensions.space16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.onSurface,
              semanticsLabel: 'Loading',
            ),
          )
        else if (icon != null || destructive)
          Icon(icon ?? Icons.warning_amber),
        Text(label, textAlign: TextAlign.center),
      ],
    );
    final button = switch (variant) {
      AppButtonVariant.outlined => OutlinedButton(
        style: style,
        onPressed: action,
        child: content,
      ),
      AppButtonVariant.text => TextButton(
        style: style,
        onPressed: action,
        child: content,
      ),
      _ => FilledButton(style: style, onPressed: action, child: content),
    };
    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}
