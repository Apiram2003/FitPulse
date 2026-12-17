import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import 'app_button.dart';

enum GuestChoice { createAccount, signIn, continueAsGuest }

class GuestAccessDialog extends StatelessWidget {
  const GuestAccessDialog({super.key});
  static Future<GuestChoice> show(BuildContext context) async =>
      await showDialog<GuestChoice>(
        context: context,
        builder: (_) => const GuestAccessDialog(),
      ) ??
      GuestChoice.continueAsGuest;
  @override
  Widget build(BuildContext context) => Dialog(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.sectionGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.lock_outline,
            semanticLabel: 'Restricted access',
            color: Theme.of(context).colorScheme.primary,
            size: AppDimensions.space32,
          ),
          const SizedBox(height: AppDimensions.space12),
          Semantics(
            namesRoute: true,
            header: true,
            child: Text(
              'Account required',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          const Text(
            'Sign in or create an account to save and access personal records. Guests can still explore the demo.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppDimensions.sectionGap),
          AppButton(
            label: 'Create Account',
            onPressed: () => Navigator.pop(context, GuestChoice.createAccount),
          ),
          const SizedBox(height: AppDimensions.space8),
          AppButton(
            label: 'Sign In',
            variant: AppButtonVariant.outlined,
            onPressed: () => Navigator.pop(context, GuestChoice.signIn),
          ),
          AppButton(
            label: 'Continue as Guest',
            variant: AppButtonVariant.text,
            onPressed: () =>
                Navigator.pop(context, GuestChoice.continueAsGuest),
          ),
        ],
      ),
    ),
  );
}
