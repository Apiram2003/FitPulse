import 'package:flutter/material.dart';

import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../widgets/auth_form.dart';

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});
  @override
  Widget build(BuildContext context) => AuthForm(
    title: 'Forgot Password',
    description: 'Enter your account email to request a reset link. Email delivery is not connected yet.',
    action: 'Send Reset Link',
    fields: [
      Builder(
        builder: (field) => AppTextField(
          label: 'Email address',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          validator: FormValidators.email,
          onSubmitted: (_) => AuthForm.submit(field),
        ),
      ),
    ],
    links: [
      AppButton(
        label: 'Back to Sign In',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}
