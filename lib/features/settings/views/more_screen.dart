import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/routes/route_guard.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/guest_access_dialog.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.access, required this.onExit});
  final AccessState access;
  final VoidCallback onExit;

  Future<void> _open(BuildContext context, String route) async {
    if (!ModalRoute.of(context)!.isCurrent) return;
    if (access == AccessState.guest && !RouteGuard.allows(route, access)) {
      final choice = await GuestAccessDialog.show(context);
      if (!context.mounted || choice == GuestChoice.continueAsGuest) return;
      route = choice == GuestChoice.signIn
          ? AppRoutes.login
          : AppRoutes.registration;
    }
    Navigator.pushNamed(context, route);
  }

  @override
  Widget build(BuildContext context) {
    final items = {
      AppRoutes.goals: 'Fitness Goals',
      AppRoutes.analytics: 'Analytics',
      ...AppRoutes.personal,
      AppRoutes.appearance: 'Appearance',
      AppRoutes.termsOfService: 'Terms of Service',
      AppRoutes.privacyPolicy: 'Privacy Policy',
      AppRoutes.help: 'Help and Support',
      AppRoutes.about: 'About FitPulse',
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items.entries)
            AppCard(
              onTap: () => _open(context, item.key),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.value,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (item.key != AppRoutes.appearance &&
                            item.key != AppRoutes.goals &&
                            item.key != AppRoutes.analytics &&
                            !AppRoutes.legal.contains(item.key))
                          Text(
                            'In development',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    RouteGuard.allows(item.key, access)
                        ? Icons.chevron_right
                        : Icons.lock_outline,
                    semanticLabel: RouteGuard.allows(item.key, access)
                        ? null
                        : 'Account required',
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppDimensions.space12),
          AppButton(
            label: access == AccessState.guest ? 'Exit Guest Mode' : 'Logout',
            icon: Icons.logout,
            variant: AppButtonVariant.outlined,
            onPressed: () async {
              if (access == AccessState.guest) {
                onExit();
                return;
              }
              final confirmed = await const ConfirmationDialog(
                title: 'Sign out?',
                message: 'You will need to sign in again to access your account.',
                confirmLabel: 'Logout',
              ).show(context);
              if (confirmed && context.mounted) onExit();
            },
          ),
        ],
      ),
    );
  }
}
