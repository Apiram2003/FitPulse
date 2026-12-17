import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';
import '../widgets/auth_form.dart';

class EmailVerificationScreen extends StatelessWidget {
  const EmailVerificationScreen({super.key, required this.registeredEmail});
  final String? registeredEmail;
  @override
  Widget build(BuildContext context) => AuthForm(
    title: 'Verify your email',
    description: 'Open the verification link in your inbox, then return here to check your email status.',
    action: 'Check Verification',
    verification: true,
    fields: [Text(registeredEmail ?? 'Registered email unavailable')],
    links: [
      Builder(
        builder: (field) => AppButton(
          label: 'Resend Verification Email',
          variant: AppButtonVariant.outlined,
          onPressed: () => AuthForm.submit(field),
        ),
      ),
      AppButton(
        label: 'Return to Sign In',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          ModalRoute.withName(AppRoutes.welcome),
        ),
      ),
    ],
  );
}
