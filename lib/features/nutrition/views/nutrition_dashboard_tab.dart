import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/guest_access_dialog.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../goals/models/fitness_goal.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../models/meal_record.dart';
import '../viewmodels/nutrition_viewmodel.dart';
import 'meal_record_editor_screen.dart';

/// Nutrition tab dashboard displaying daily totals, meal categories, recent
/// meals, and navigation to Food Library, Meal Planner, Favourites, and History.
class NutritionDashboardTab extends StatelessWidget {
  const NutritionDashboardTab({super.key});

  String _formatLabel(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<bool> _requireAuthenticated(
    BuildContext context,
    NutritionViewModel vm,
  ) async {
    if (!vm.isGuest) return true;
    final choice = await GuestAccessDialog.show(context);
    if (!context.mounted) return false;
    if (choice == GuestChoice.signIn) {
      await Navigator.of(context).pushNamed(AppRoutes.login);
    } else if (choice == GuestChoice.createAccount) {
      await Navigator.of(context).pushNamed(AppRoutes.registration);
    }
    return false;
  }

  Future<void> _openMealEditor(
    BuildContext context,
    NutritionViewModel vm, {
    MealRecord? existing,
    String? initialCategory,
  }) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MealRecordEditorScreen(
          existing: existing,
          initialCategory: initialCategory,
          initialDate: vm.selectedDate,
        ),
      ),
    );
  }

  Future<void> _deleteMeal(
    BuildContext context,
    NutritionViewModel vm,
    MealRecord meal,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete meal record?',
      message:
          'Delete ${_formatLabel(meal.mealCategory)} (${meal.totalCalories.toStringAsFixed(0)} kcal)? Daily nutrition totals will be recalculated.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await vm.deleteMealRecord(meal.mealId);
  }

  Future<void> _pickDate(BuildContext context, NutritionViewModel vm) async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(vm.selectedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      vm.setSelectedDate(FitPulseDateTime.formatLocalDate(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<NutritionViewModel>();

    if (vm.isLoading && vm.bundledFoods.isEmpty) {
      return const LoadingStateWidget(message: 'Loading nutrition data');
    }
    if (vm.errorMessage != null && vm.bundledFoods.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: ErrorStateWidget(
            title: 'Unable to load nutrition',
            message: vm.errorMessage!,
            onRetry: vm.load,
          ),
        ),
      );
    }

    final isGuest = vm.isGuest;
    final selectedDate = vm.selectedDate;
    final summary = vm.dailySummaryForDate(selectedDate);
    final totals = summary.totals;
    final todayKey = FitPulseDateTime.formatLocalDate(DateTime.now());
    final recentMeals = vm.mealRecords.take(5).toList();

    return ListView(
      padding: const EdgeInsets.all(AppDimensions.screenPadding),
      children: [
        if (isGuest && vm.guestDemo != null) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vm.guestDemo!.label,
                  style: theme.textTheme.titleMedium!.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  vm.guestDemo!.disclaimer,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Sample Intake: ${vm.guestDemo!.summary.dailyCaloriesKcal.toStringAsFixed(0)} / ${vm.guestDemo!.summary.dailyCalorieTargetKcal.toStringAsFixed(0)} kcal (fictional)',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
        ],
        if (vm.hasPendingWrites || vm.hasCachedOnlyData) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: SyncStatusIndicator(
              status: vm.hasPendingWrites
                  ? SyncStatus.pending
                  : SyncStatus.offline,
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
        ],
        if (!isGuest) ...[
          AppCard(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => vm.shiftSelectedDate(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickDate(context, vm),
                    borderRadius: BorderRadius.circular(
                      AppDimensions.smallRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppDimensions.space8,
                      ),
                      child: Column(
                        children: [
                          Text(
                            selectedDate == todayKey
                                ? 'Today ($selectedDate)'
                                : selectedDate,
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            'Tap to choose date',
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  onPressed: () => vm.shiftSelectedDate(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily Nutrition Summary',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                if (!summary.hasRecordedMeals)
                  Text(
                    'No meals recorded for $selectedDate.',
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else ...[
                  Text(
                    '${totals.caloriesKcal.toStringAsFixed(0)} kcal',
                    style: theme.textTheme.headlineSmall!.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Wrap(
                    spacing: AppDimensions.space12,
                    runSpacing: AppDimensions.space8,
                    children: [
                      Text('Protein: ${totals.proteinG.toStringAsFixed(1)} g'),
                      Text(
                        'Carbs: ${totals.carbohydratesG.toStringAsFixed(1)} g',
                      ),
                      Text('Fat: ${totals.fatG.toStringAsFixed(1)} g'),
                      Text('Fibre: ${totals.formatFibre()}'),
                    ],
                  ),
                ],
                const SizedBox(height: AppDimensions.space8),
                Text(
                  () {
                    final calGoal = context
                        .watch<GoalsViewModel?>()
                        ?.activeGoalForMetric(GoalMetricType.calories)
                        ?.targetValue;
                    return calGoal != null
                        ? 'Calorie Goal: ${calGoal.toStringAsFixed(0)} kcal (estimates only, not medical advice).'
                        : 'Nutrition goals: Not configured (estimates only, not medical advice).';
                  }(),
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
        ],
        Wrap(
          spacing: AppDimensions.space8,
          runSpacing: AppDimensions.space8,
          children: [
            AppButton(
              label: 'Add Meal',
              onPressed: () => _openMealEditor(context, vm),
            ),
            AppButton(
              label: 'Food Library',
              variant: AppButtonVariant.outlined,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.foodLibrary),
            ),
            AppButton(
              label: 'Meal Planner',
              variant: AppButtonVariant.outlined,
              onPressed: () async {
                if (!await _requireAuthenticated(context, vm) ||
                    !context.mounted) {
                  return;
                }
                await Navigator.of(context).pushNamed(AppRoutes.mealPlanner);
              },
            ),
            AppButton(
              label: 'Favourite Foods',
              variant: AppButtonVariant.outlined,
              onPressed: () async {
                if (!await _requireAuthenticated(context, vm) ||
                    !context.mounted) {
                  return;
                }
                await Navigator.of(context).pushNamed(AppRoutes.favouriteFoods);
              },
            ),
            AppButton(
              label: 'Nutrition History',
              variant: AppButtonVariant.outlined,
              onPressed: () async {
                if (!await _requireAuthenticated(context, vm) ||
                    !context.mounted) {
                  return;
                }
                await Navigator.of(
                  context,
                ).pushNamed(AppRoutes.nutritionHistory);
              },
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.space16),
        if (!isGuest) ...[
          for (final cat in MealRecord.allowedCategories) ...[
            _CategorySection(
              title: _formatLabel(cat),
              meals: vm.mealsByCategory(selectedDate, cat),
              onAdd: () => _openMealEditor(context, vm, initialCategory: cat),
              onEdit: (m) => _openMealEditor(context, vm, existing: m),
              onDelete: (m) => _deleteMeal(context, vm, m),
            ),
            const SizedBox(height: AppDimensions.space12),
          ],
          Text('Recent Meal Records', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppDimensions.space8),
          if (recentMeals.isEmpty)
            const EmptyStateWidget(
              icon: Icons.restaurant_outlined,
              title: 'No meal records yet',
              description:
                  'Record your breakfast, lunch, dinner, or snacks to track nutrition.',
            )
          else
            for (final meal in recentMeals)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                child: AppCard(
                  onTap: () => _openMealEditor(context, vm, existing: meal),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_formatLabel(meal.mealCategory)} · ${meal.mealDate}',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppDimensions.space4),
                            Text(
                              '${meal.foodItems.length} item(s) · ${meal.totalCalories.toStringAsFixed(0)} kcal',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (meal.syncMetadata?.hasPendingWrites == true)
                        const Padding(
                          padding: EdgeInsets.only(right: AppDimensions.space8),
                          child: SyncStatusIndicator(status: SyncStatus.pending),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
        ] else ...[
          const EmptyStateWidget(
            icon: Icons.lock_outline,
            title: 'Personal meal tracking requires an account',
            description:
                'Sign in or create an account to record meals, plan ahead, and save favourites.',
          ),
        ],
      ],
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.title,
    required this.meals,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final List<MealRecord> meals;
  final VoidCallback onAdd;
  final ValueChanged<MealRecord> onEdit;
  final ValueChanged<MealRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryKcal = meals.fold<double>(0, (s, m) => s + m.totalCalories);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$title · ${categoryKcal.toStringAsFixed(0)} kcal',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          if (meals.isEmpty)
            Text(
              'No items recorded',
              style: theme.textTheme.bodySmall!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final m in meals)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  m.foodItems.map((i) => i.foodName).join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${m.totalCalories.toStringAsFixed(0)} kcal · P ${m.totalProtein.toStringAsFixed(1)}g · C ${m.totalCarbohydrates.toStringAsFixed(1)}g · F ${m.totalFat.toStringAsFixed(1)}g',
                ),
                trailing: IconButton(
                  tooltip: 'Delete meal',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDelete(m),
                ),
                onTap: () => onEdit(m),
              ),
        ],
      ),
    );
  }
}
