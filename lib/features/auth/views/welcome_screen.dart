import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onGuest});
  final VoidCallback onGuest;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        actions: [
          IconButton(
            tooltip: 'Appearance',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.appearance),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.monitor_heart_outlined,
                  size: AppDimensions.space48,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: AppDimensions.space12),
                Text(
                  'FitPulse',
                  style: theme.textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Explore FitPulse as a guest.',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimensions.space32),
                AppButton(
                  label: 'Sign In',
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.login),
                ),
                const SizedBox(height: AppDimensions.space12),
                AppButton(
                  label: 'Create Account',
                  variant: AppButtonVariant.outlined,
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.registration),
                ),
                const SizedBox(height: AppDimensions.space12),
                AppButton(
                  label: 'Continue as Guest',
                  variant: AppButtonVariant.text,
                  onPressed: onGuest,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
