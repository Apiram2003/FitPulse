import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.initialValue,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.suffixIcon,
    this.password = false,
    this.readOnly = false,
    this.enabled = true,
    this.unit,
    this.maxLength,
    this.maxLines = 1,
  }) : assert(controller == null || initialValue == null),
       assert(!password || suffixIcon == null),
       assert(!password || maxLines == 1);
  final String label;
  final String? hint, initialValue, unit;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged, onSubmitted;
  final IconData? prefixIcon, suffixIcon;
  final bool password, readOnly, enabled;
  final int? maxLength;
  final int maxLines;
  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool visible = false;
  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    initialValue: widget.initialValue,
    keyboardType:
        widget.keyboardType ??
        (widget.password ? TextInputType.visiblePassword : null),
    textInputAction: widget.textInputAction,
    validator: widget.validator,
    onChanged: widget.onChanged,
    onFieldSubmitted: widget.onSubmitted,
    enabled: widget.enabled,
    readOnly: widget.readOnly,
    maxLength: widget.maxLength,
    maxLines: widget.maxLines,
    obscureText: widget.password && !visible,
    autocorrect: !widget.password,
    enableSuggestions: !widget.password,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      suffixText: widget.unit,

      prefixIcon: widget.prefixIcon == null ? null : Icon(widget.prefixIcon),
      suffixIcon: widget.password
          ? IconButton(
              tooltip: visible ? 'Hide password' : 'Show password',
              onPressed: widget.enabled
                  ? () => setState(() => visible = !visible)
                  : null,
              icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
            )
          : widget.suffixIcon == null
          ? null
          : Icon(widget.suffixIcon),
    ),
    errorBuilder: (context, message) => Padding(
      padding: const EdgeInsets.only(top: AppDimensions.space4),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall!
            .copyWith(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}
