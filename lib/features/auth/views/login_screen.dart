import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../widgets/auth_form.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.onGuest});
  final VoidCallback onGuest;
  @override
  Widget build(BuildContext context) => AuthForm(
    title: 'Welcome back',
    description: 'Sign in to FitPulse. Account services are not connected yet.',
    action: 'Sign In',
    fields: [
      const AppTextField(
        label: 'Email address',
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        validator: FormValidators.email,
      ),
      Builder(
        builder: (field) => AppTextField(
          label: 'Password',
          password: true,
          textInputAction: TextInputAction.done,
          validator: FormValidators.loginPassword,
          onSubmitted: (_) => AuthForm.submit(field),
        ),
      ),
    ],
    links: [
      AppButton(
        label: 'Forgot Password',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pushNamed(context, AppRoutes.forgotPassword),
      ),
      AppButton(
        label: 'Create Account',
        variant: AppButtonVariant.outlined,
        onPressed: () => Navigator.pushNamed(context, AppRoutes.registration),
      ),
      AppButton(
        label: 'Continue as Guest',
        variant: AppButtonVariant.text,
        onPressed: onGuest,
      ),
    ],
  );
}
