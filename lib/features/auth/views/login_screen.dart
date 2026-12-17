import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../viewmodels/auth_session_controller.dart';
import '../widgets/auth_form.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onGuest});
  final VoidCallback onGuest;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submitLive(AuthSessionController session) async {
    FocusScope.of(context).unfocus();
    if (session.isBusy) return;
    final form = _formKey.currentState;
    if (form == null) return;
    final errors = form.validateGranularly();
    if (errors.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = errors.first.context;
        if (target.mounted) Scrollable.ensureVisible(target, alignment: 0.4);
      });
      return;
    }

    final ok = await session.signIn(
      email: _email.text,
      password: _password.text,
    );
    if (!mounted || !ok) return;

    final nextRoute = switch (session.status) {
      AuthSessionStatus.authenticatedUnverified => AppRoutes.verifyEmail,
      AuthSessionStatus.verifiedIncompleteProfile => AppRoutes.profileSetup,
      AuthSessionStatus.verifiedCompletedProfile => AppRoutes.main,
      _ => null,
    };
    if (nextRoute != null) {
      Navigator.pushNamedAndRemoveUntil(context, nextRoute, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSessionController?>();
    if (session == null) {
      return AuthForm(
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
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.forgotPassword),
          ),
          AppButton(
            label: 'Create Account',
            variant: AppButtonVariant.outlined,
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.registration),
          ),
          AppButton(
            label: 'Continue as Guest',
            variant: AppButtonVariant.text,
            onPressed: widget.onGuest,
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('FitPulse'), leading: const BackButton()),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Welcome back', style: theme.textTheme.displaySmall),
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Sign in to FitPulse.',
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.sectionGap),
                AppTextField(
                  label: 'Email address',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.email,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                AppTextField(
                  label: 'Password',
                  controller: _password,
                  password: true,
                  textInputAction: TextInputAction.done,
                  validator: FormValidators.loginPassword,
                  onSubmitted: (_) => _submitLive(session),
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                if (session.isBusy) ...[
                  const LoadingStateWidget(message: 'Signing in'),
                  const SizedBox(height: AppDimensions.space12),
                ] else if (session.errorMessage != null) ...[
                  ErrorStateWidget(title: session.errorMessage!),
                  const SizedBox(height: AppDimensions.space12),
                ],
                AppButton(
                  label: 'Sign In',
                  loading: session.isBusy,
                  onPressed: session.isBusy ? null : () => _submitLive(session),
                ),
                AppButton(
                  label: 'Forgot Password',
                  variant: AppButtonVariant.text,
                  onPressed: session.isBusy
                      ? null
                      : () {
                          session.clearMessages();
                          Navigator.pushNamed(context, AppRoutes.forgotPassword);
                        },
                ),
                AppButton(
                  label: 'Create Account',
                  variant: AppButtonVariant.outlined,
                  onPressed: session.isBusy
                      ? null
                      : () {
                          session.clearMessages();
                          Navigator.pushNamed(context, AppRoutes.registration);
                        },
                ),
                AppButton(
                  label: 'Continue as Guest',
                  variant: AppButtonVariant.text,
                  onPressed: session.isBusy ? null : widget.onGuest,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
