import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/guest_access_dialog.dart';

/// Reusable Quick Add bottom sheet for M07.8 Main Dashboard.
class QuickAddBottomSheet extends StatelessWidget {
  const QuickAddBottomSheet({
    super.key,
    required this.isGuest,
    required this.onSelectTab,
    this.onAddMeal,
    this.onAddWater,
    this.onAddSleep,
    this.onAddWeight,
  });

  final bool isGuest;
  final void Function(int tabIndex) onSelectTab;
  final VoidCallback? onAddMeal;
  final VoidCallback? onAddWater;
  final VoidCallback? onAddSleep;
  final VoidCallback? onAddWeight;

  static Future<void> show(
    BuildContext context, {
    required bool isGuest,
    required void Function(int tabIndex) onSelectTab,
    VoidCallback? onAddMeal,
    VoidCallback? onAddWater,
    VoidCallback? onAddSleep,
    VoidCallback? onAddWeight,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickAddBottomSheet(
        isGuest: isGuest,
        onSelectTab: onSelectTab,
        onAddMeal: onAddMeal,
        onAddWater: onAddWater,
        onAddSleep: onAddSleep,
        onAddWeight: onAddWeight,
      ),
    );
  }

  Future<void> _handleAction(BuildContext context, VoidCallback action) async {
    Navigator.of(context).pop();
    if (isGuest) {
      final choice = await GuestAccessDialog.show(context);
      if (!context.mounted) return;
      if (choice == GuestChoice.signIn) {
        await Navigator.of(context).pushNamed(AppRoutes.login);
      } else if (choice == GuestChoice.createAccount) {
        await Navigator.of(context).pushNamed(AppRoutes.registration);
      }
      return;
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quick Add', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppDimensions.space12),
            ListTile(
              leading: const Icon(Icons.fitness_center),
              title: const Text('Start or Log Workout'),
              onTap: () => _handleAction(context, () => onSelectTab(1)),
            ),
            ListTile(
              leading: const Icon(Icons.restaurant_outlined),
              title: const Text('Add Meal'),
              onTap: () => _handleAction(
                context,
                onAddMeal ?? () => onSelectTab(2),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.water_drop_outlined),
              title: const Text('Add Water'),
              onTap: () => _handleAction(
                context,
                onAddWater ??
                    () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.waterDashboard),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.bedtime_outlined),
              title: const Text('Add Sleep Record'),
              onTap: () => _handleAction(
                context,
                onAddSleep ??
                    () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.sleepDashboard),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.monitor_weight_outlined),
              title: const Text('Add Weight Record'),
              onTap: () => _handleAction(
                context,
                onAddWeight ?? () => onSelectTab(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
