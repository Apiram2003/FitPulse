import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../viewmodels/auth_session_controller.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onGuest});
  final VoidCallback onGuest;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _navigated = false;

  void _maybeRestoreRoute(AuthSessionController session) {
    if (_navigated) return;
    final target = switch (session.status) {
      AuthSessionStatus.authenticatedUnverified => AppRoutes.verifyEmail,
      AuthSessionStatus.verifiedIncompleteProfile => AppRoutes.profileSetup,
      AuthSessionStatus.verifiedCompletedProfile => AppRoutes.main,
      _ => null,
    };
    if (target == null) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        _navigated = false;
        return;
      }
      Navigator.pushNamedAndRemoveUntil(context, target, (_) => false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<AuthSessionController?>();
    if (session != null) {
      _maybeRestoreRoute(session);
    }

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
                if (session?.status == AuthSessionStatus.recoverableError &&
                    session?.errorMessage != null) ...[
                  const SizedBox(height: AppDimensions.space16),
                  ErrorStateWidget(
                    title: session!.errorMessage!,
                    onRetry: () => session.restoreSession(),
                  ),
                ],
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
                  onPressed: widget.onGuest,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
