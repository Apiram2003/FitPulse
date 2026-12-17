import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../widgets/auth_form.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final password = TextEditingController();
  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthForm(
    title: 'Create Account',
    description:
        'Step 1 of 2 · Account details. Registration is not connected yet.',
    action: 'Register',
    fields: [
      const AppTextField(
        label: 'Full name',
        keyboardType: TextInputType.name,
        textInputAction: TextInputAction.next,
        validator: FormValidators.requiredText,
      ),
      const AppTextField(
        label: 'Email address',
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        validator: FormValidators.email,
      ),
      AppTextField(
        label: 'Password',
        hint: 'At least 8 characters',
        controller: password,
        password: true,
        textInputAction: TextInputAction.next,
        validator: FormValidators.registrationPassword,
      ),
      AppTextField(
        label: 'Confirm password',
        password: true,
        textInputAction: TextInputAction.done,
        validator: (v) => FormValidators.confirm(v, password.text),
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
              onChanged: field.didChange,
              title: const Text('I accept the Terms and Privacy Policy'),
              subtitle: const Text(
                'Accept Terms of Service and acknowledge Privacy Policy (v1.0). Registration is not connected yet.',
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
    ],
    links: [
      AppButton(
        label: 'Go back',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}
