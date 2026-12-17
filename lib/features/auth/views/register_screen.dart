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

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _acceptedTerms = false;

  @override
  void dispose() {
    _fullName.dispose();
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

    final ok = await session.register(
      fullName: _fullName.text,
      email: _email.text,
      password: _password.text,
      acceptedTerms: _acceptedTerms,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.verifyEmail,
        (_) => false,
      );
    }
  }

  List<Widget> _buildFields({required bool live}) => [
    AppTextField(
      label: 'Full name',
      controller: live ? _fullName : null,
      keyboardType: TextInputType.name,
      textInputAction: TextInputAction.next,
      validator: FormValidators.requiredText,
    ),
    AppTextField(
      label: 'Email address',
      controller: live ? _email : null,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      validator: FormValidators.email,
    ),
    AppTextField(
      label: 'Password',
      hint: 'At least 8 characters',
      controller: _password,
      password: true,
      textInputAction: TextInputAction.next,
      validator: FormValidators.registrationPassword,
    ),
    AppTextField(
      label: 'Confirm password',
      password: true,
      textInputAction: TextInputAction.done,
      validator: (v) => FormValidators.confirm(v, _password.text),
    ),
    FormField<bool>(
      initialValue: false,
      validator: FormValidators.terms,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: field.value,
            onChanged: (value) {
              _acceptedTerms = value ?? false;
              field.didChange(value);
            },
            title: const Text('I accept the Terms and Privacy Policy'),
            subtitle: Text(
              live
                  ? 'Accept Terms of Service and acknowledge Privacy Policy (v1.0).'
                  : 'Accept Terms of Service and acknowledge Privacy Policy (v1.0). Registration is not connected yet.',
            ),
          ),
          Wrap(
            spacing: AppDimensions.space8,
            children: [
              AppButton(
                label: 'Terms of Service',
                variant: AppButtonVariant.text,
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.termsOfService),
              ),
              AppButton(
                label: 'Privacy Policy',
                variant: AppButtonVariant.text,
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.privacyPolicy),
              ),
            ],
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(top: AppDimensions.space4),
              child: Text(
                field.errorText!,
                style: Theme.of(context).textTheme.bodySmall!
                    .copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSessionController?>();
    if (session == null) {
      return AuthForm(
        title: 'Create Account',
        description:
            'Step 1 of 2 · Account details. Registration is not connected yet.',
        action: 'Register',
        fields: _buildFields(live: false),
        links: [
          AppButton(
            label: 'Go back',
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
                    'Create Account',
                    style: theme.textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Step 1 of 2 · Account details.',
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.sectionGap),
                for (final field in _buildFields(live: true)) ...[
                  field,
                  const SizedBox(height: AppDimensions.fieldGap),
                ],
                if (session.isBusy) ...[
                  const LoadingStateWidget(message: 'Creating account'),
                  const SizedBox(height: AppDimensions.space12),
                ] else if (session.errorMessage != null) ...[
                  ErrorStateWidget(title: session.errorMessage!),
                  const SizedBox(height: AppDimensions.space12),
                ],
                AppButton(
                  label: 'Register',
                  loading: session.isBusy,
                  onPressed: session.isBusy ? null : () => _submitLive(session),
                ),
                AppButton(
                  label: 'Go back',
                  variant: AppButtonVariant.text,
                  onPressed: session.isBusy ? null : () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
