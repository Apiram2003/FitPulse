import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../viewmodels/auth_session_controller.dart';
import '../widgets/auth_form.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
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

    await session.sendPasswordReset(email: _email.text);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSessionController?>();
    if (session == null) {
      return AuthForm(
        title: 'Forgot Password',
        description:
            'Enter your account email to request a reset link. Email delivery is not connected yet.',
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
                  child: Text(
                    'Forgot Password',
                    style: theme.textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Enter your account email to request a password reset link.',
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.sectionGap),
                AppTextField(
                  label: 'Email address',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  validator: FormValidators.email,
                  onSubmitted: (_) => _submitLive(session),
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                if (session.isBusy) ...[
                  const LoadingStateWidget(message: 'Sending reset link'),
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
                  label: 'Send Reset Link',
                  loading: session.isBusy,
                  onPressed: session.isBusy ? null : () => _submitLive(session),
                ),
                AppButton(
                  label: 'Back to Sign In',
                  variant: AppButtonVariant.text,
                  onPressed: session.isBusy
                      ? null
                      : () {
                          session.clearMessages();
                          Navigator.pop(context);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
