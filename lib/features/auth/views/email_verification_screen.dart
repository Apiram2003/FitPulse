import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../viewmodels/auth_session_controller.dart';
import '../widgets/auth_form.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key, required this.registeredEmail});
  final String? registeredEmail;

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  Future<void> _check(AuthSessionController session) async {
    final verified = await session.checkVerification();
    if (!mounted) return;
    if (verified) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.profileSetup,
        (_) => false,
      );
    } else if (session.status == AuthSessionStatus.unauthenticated) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => route.settings.name == AppRoutes.welcome,
      );
    }
  }

  Future<void> _returnToSignIn(AuthSessionController session) async {
    await session.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.login,
      (route) => route.settings.name == AppRoutes.welcome,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSessionController?>();
    if (session == null) {
      return AuthForm(
        title: 'Verify your email',
        description:
            'Open the verification link in your inbox, then return here to check your email status.',
        action: 'Check Verification',
        verification: true,
        fields: [Text(widget.registeredEmail ?? 'Registered email unavailable')],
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
              (route) => route.settings.name == AppRoutes.welcome,
            ),
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    final email = session.user?.email ?? widget.registeredEmail;
    return Scaffold(
      appBar: AppBar(title: const Text('FitPulse'), leading: const BackButton()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Verify your email',
                  style: theme.textTheme.displaySmall,
                ),
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                'Open the verification link in your inbox, then tap "I\'ve verified my email" to check your status.',
                style: theme.textTheme.bodyLarge!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppDimensions.sectionGap),
              Text(
                email ?? 'Registered email unavailable',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppDimensions.sectionGap),
              if (session.isBusy) ...[
                const LoadingStateWidget(message: 'Checking verification'),
                const SizedBox(height: AppDimensions.space12),
              ] else if (session.errorMessage != null) ...[
                ErrorStateWidget(title: session.errorMessage!),
                const SizedBox(height: AppDimensions.space12),
              ] else if (session.infoMessage != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    session.infoMessage!,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: AppDimensions.space12),
              ],
              AppButton(
                label: "I've verified my email",
                loading: session.isBusy,
                onPressed: session.isBusy ? null : () => _check(session),
              ),
              const SizedBox(height: AppDimensions.space8),
              AppButton(
                label: 'Resend Verification Email',
                variant: AppButtonVariant.outlined,
                onPressed: session.isBusy
                    ? null
                    : () => session.resendVerificationEmail(),
              ),
              const SizedBox(height: AppDimensions.space8),
              AppButton(
                label: 'Return to Sign In',
                variant: AppButtonVariant.text,
                onPressed: session.isBusy
                    ? null
                    : () => _returnToSignIn(session),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
