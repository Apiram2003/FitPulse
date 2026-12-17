import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/routes/route_guard.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../settings/views/more_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({
    super.key,
    required this.access,
    required this.onExit,
  });
  final AccessState access;
  final VoidCallback onExit;
  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  static const tabs = [
    ('Home', Icons.home_outlined, Icons.home, 'Dashboard'),
    (
      'Workout',
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      'Workout plans',
    ),
    ('Nutrition', Icons.restaurant_outlined, Icons.restaurant, 'Meal records'),
    ('Health', Icons.favorite_border, Icons.favorite, 'Health records'),
    ('More', Icons.menu, Icons.menu_open, 'More'),
  ];
  int index = 0;
  late final pages = <Widget>[
    Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        child: EmptyStateWidget(
          icon: tabs[0].$2,
          title: tabs[0].$4,
          description: 'This section is still in development.',
        ),
      ),
    ),
    _LibraryHubTab(
      title: 'Exercise Library',
      description: 'Browse 44 bundled exercises offline by muscle group, tracking type, and equipment.',
      buttonLabel: 'Open Exercise Library',
      routeName: AppRoutes.exerciseLibrary,
      emptyIcon: tabs[1].$2,
      emptyTitle: tabs[1].$4,
    ),
    _LibraryHubTab(
      title: 'Food Library',
      description: 'Browse 54 Sri Lankan and international foods offline with gram-based nutrition calculation.',
      buttonLabel: 'Open Food Library',
      routeName: AppRoutes.foodLibrary,
      emptyIcon: tabs[2].$2,
      emptyTitle: tabs[2].$4,
    ),
    Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        child: EmptyStateWidget(
          icon: tabs[3].$2,
          title: tabs[3].$4,
          description: 'This section is still in development.',
        ),
      ),
    ),
    MoreScreen(access: widget.access, onExit: widget.onExit),
  ];
  void select(int next) {
    if (index != next) setState(() => index = next);
  }

  @override
  Widget build(BuildContext context) {
    final enlarged = MediaQuery.textScalerOf(context).scale(12) > 12;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (index == 0) {
          widget.onExit();
        } else {
          select(0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tabs[index].$1),
          actions: [
            if (widget.access == AccessState.guest)
              Padding(
                padding: const EdgeInsets.only(
                  right: AppDimensions.screenPadding,
                ),
                child: Text(
                  'Guest',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else if (widget.access == AccessState.eligible)
              Builder(
                builder: (context) {
                  final session = context.watch<AuthSessionController?>();
                  final name =
                      session?.profile?.fullName ?? session?.user?.displayName;
                  if (name == null || name.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(
                      right: AppDimensions.screenPadding,
                    ),
                    child: Text(
                      name,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  );
                },
              ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: index, children: pages),
        ),
        bottomNavigationBar: NavigationBar(
          height: enlarged ? AppDimensions.space48 * 2 : null,
          selectedIndex: index,
          onDestinationSelected: select,
          destinations: [
            for (final tab in tabs)
              NavigationDestination(
                icon: Icon(tab.$2),
                selectedIcon: Icon(tab.$3),
                label: tab.$1,
              ),
          ],
        ),
      ),
    );
  }
}

class _LibraryHubTab extends StatelessWidget {
  const _LibraryHubTab({
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.routeName,
    required this.emptyIcon,
    required this.emptyTitle,
  });

  final String title;
  final String description;
  final String buttonLabel;
  final String routeName;
  final IconData emptyIcon;
  final String emptyTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.space12),
                AppButton(
                  label: buttonLabel,
                  onPressed: () => Navigator.of(context).pushNamed(routeName),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sectionGap),
          EmptyStateWidget(
            icon: emptyIcon,
            title: emptyTitle,
            description: 'This section is still in development.',
          ),
        ],
      ),
    );
  }
}
