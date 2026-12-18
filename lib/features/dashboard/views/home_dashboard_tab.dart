import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/guest_access_dialog.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../goals/models/fitness_goal.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../../goals/widgets/daily_goal_progress_widget.dart';
import '../../health/models/sleep_calculator.dart';
import '../../health/viewmodels/sleep_viewmodel.dart';
import '../../health/viewmodels/water_viewmodel.dart';
import '../../health/viewmodels/weight_viewmodel.dart';
import '../../health/views/sleep_dashboard_screen.dart';
import '../../health/views/weight_history_screen.dart';
import '../../nutrition/viewmodels/nutrition_viewmodel.dart';
import '../../nutrition/views/meal_record_editor_screen.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../../workout/viewmodels/workout_viewmodel.dart';
import '../models/dashboard_summary.dart';
import '../widgets/quick_add_bottom_sheet.dart';

/// Complete M07.8 Home Dashboard integrating Workout, Nutrition, Water, Sleep,
/// Weight & BMI, Daily Goal Progress, Weekly Overview, Recent Activity, and
/// Quick Add without duplicating Firestore listeners.
class HomeDashboardTab extends StatefulWidget {
  const HomeDashboardTab({
    super.key,
    required this.onSelectTab,
    this.isGuestOverride,
  });

  final void Function(int tabIndex) onSelectTab;
  final bool? isGuestOverride;

  @override
  State<HomeDashboardTab> createState() => _HomeDashboardTabState();
}

class _HomeDashboardTabState extends State<HomeDashboardTab> {
  String _selectedDate = FitPulseDateTime.formatLocalDate(DateTime.now());

  void _changeDate(String nextDate, GoalsViewModel goalsVm) {
    final today = FitPulseDateTime.formatLocalDate(DateTime.now());
    if (nextDate.compareTo(today) > 0) return;
    setState(() => _selectedDate = nextDate);
    goalsVm.selectDate(nextDate);
  }

  void _shiftDate(int deltaDays, GoalsViewModel goalsVm) {
    final parsed =
        FitPulseDateTime.tryParseLocalDate(_selectedDate) ?? DateTime.now();
    final next = FitPulseDateTime.formatLocalDate(
      parsed.add(Duration(days: deltaDays)),
    );
    _changeDate(next, goalsVm);
  }

  Future<bool> _requireAuth(BuildContext context, bool isGuest) async {
    if (!isGuest) return true;
    final choice = await GuestAccessDialog.show(context);
    if (!context.mounted) return false;
    if (choice == GuestChoice.signIn) {
      await Navigator.of(context).pushNamed(AppRoutes.login);
    } else if (choice == GuestChoice.createAccount) {
      await Navigator.of(context).pushNamed(AppRoutes.registration);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthSessionController?>();
    final workoutVm = context.watch<WorkoutViewModel>();
    final nutritionVm = context.watch<NutritionViewModel>();
    final waterVm = context.watch<WaterViewModel>();
    final sleepVm = context.watch<SleepViewModel>();
    final weightVm = context.watch<WeightViewModel>();
    final goalsVm = context.watch<GoalsViewModel>();
    final settingsVm = context.watch<SettingsViewModel?>();

    final isGuest = widget.isGuestOverride ?? goalsVm.isGuest;
    final displayName = isGuest
        ? 'Guest'
        : (auth?.profile?.fullName ?? auth?.user?.displayName ?? 'FitPulse User');
    final todayStr = FitPulseDateTime.formatLocalDate(DateTime.now());
    final greeting = DashboardSummaryEngine.greetingForHour(DateTime.now().hour);

    final allInitialLoading =
        !isGuest &&
        workoutVm.isLoading &&
        nutritionVm.isLoading &&
        waterVm.isLoading &&
        sleepVm.isLoading &&
        weightVm.isLoading &&
        goalsVm.isLoading &&
        workoutVm.sessions.isEmpty &&
        nutritionVm.mealRecords.isEmpty &&
        waterVm.records.isEmpty &&
        sleepVm.records.isEmpty &&
        weightVm.records.isEmpty &&
        goalsVm.goals.isEmpty;

    if (allInitialLoading) {
      return const LoadingStateWidget(message: 'Loading dashboard');
    }

    final anyPending =
        !isGuest &&
        (workoutVm.hasPendingWrites ||
            nutritionVm.hasPendingWrites ||
            waterVm.hasPendingWrites ||
            sleepVm.hasPendingWrites ||
            weightVm.hasPendingWrites ||
            goalsVm.hasPendingWrites);
    final anyCache =
        !isGuest &&
        (waterVm.records.any((r) => r.syncMetadata?.isFromCache ?? false) ||
            sleepVm.isFromCache ||
            goalsVm.isFromCache);
    final syncError = goalsVm.syncMessage ?? sleepVm.syncMessage;

    final moduleError =
        !isGuest &&
            (workoutVm.errorMessage != null ||
                nutritionVm.errorMessage != null ||
                waterVm.errorMessage != null ||
                sleepVm.errorMessage != null ||
                weightVm.errorMessage != null ||
                goalsVm.errorMessage != null)
        ? (goalsVm.errorMessage ??
              workoutVm.errorMessage ??
              nutritionVm.errorMessage ??
              waterVm.errorMessage ??
              sleepVm.errorMessage ??
              weightVm.errorMessage)
        : null;

    final workouts = isGuest
        ? (goalsVm.guestDemo?.workouts ?? const [])
        : workoutVm.sessions;
    final plans = isGuest ? const <Never>[] : workoutVm.plans;
    final meals = isGuest
        ? (goalsVm.guestDemo?.meals ?? const [])
        : nutritionVm.mealRecords;
    final waters = isGuest
        ? (goalsVm.guestDemo?.waters ?? const [])
        : waterVm.records;
    final sleeps = isGuest
        ? (goalsVm.guestDemo?.sleeps ?? const [])
        : sleepVm.records;
    final weights = isGuest
        ? (goalsVm.guestDemo?.weights ?? const [])
        : weightVm.records;

    final workoutSummary = DashboardSummaryEngine.summarizeWorkouts(
      date: _selectedDate,
      plans: isGuest ? const [] : plans,
      sessions: workouts,
    );
    final calGoal = goalsVm
        .activeGoalForMetric(GoalMetricType.calories)
        ?.targetValue;
    final nutritionSummary = DashboardSummaryEngine.summarizeNutrition(
      date: _selectedDate,
      meals: meals,
      calorieTarget: calGoal,
    );
    final dayWaters = waters.where((w) => w.recordDate == _selectedDate).toList();
    final waterTotalMl = dayWaters.fold<int>(0, (s, w) => s + w.quantityMl);
    final waterTargetMl = isGuest
        ? goalsVm
              .activeGoalForMetric(GoalMetricType.waterMl)
              ?.targetValue
              ?.round()
        : (waterVm.dailyTargetMl ??
              goalsVm
                  .activeGoalForMetric(GoalMetricType.waterMl)
                  ?.targetValue
                  ?.round());
    final sleepSummary = SleepCalculator.summarizeDate(
      date: _selectedDate,
      allRecords: sleeps,
      targetMinutes: isGuest
          ? goalsVm
                .activeGoalForMetric(GoalMetricType.sleepMinutes)
                ?.targetValue
                ?.round()
          : (sleepVm.dailyTargetMinutes ??
                goalsVm
                    .activeGoalForMetric(GoalMetricType.sleepMinutes)
                    ?.targetValue
                    ?.round()),
    );
    final latestSleep = sleepSummary.records.isNotEmpty
        ? sleepSummary.records.first
        : null;
    final weightTarget =
        goalsVm.activeGoalForMetric(GoalMetricType.weightKg)?.targetValue ??
        weightVm.targetWeightKg;
    final weightSummary = DashboardSummaryEngine.summarizeWeight(
      date: _selectedDate,
      weights: weights,
      profileHeightCm: isGuest ? 174.0 : auth?.profile?.heightCm,
      targetWeightKg: weightTarget,
    );
    final weeklyDays = DashboardSummaryEngine.buildWeeklyOverview(
      endDate: _selectedDate,
      workouts: workouts,
      meals: meals,
      waters: waters,
      sleeps: sleeps,
    );
    final recentActivity = DashboardSummaryEngine.buildRecentActivity(
      upToDate: _selectedDate,
      workouts: workouts,
      meals: meals,
      waters: waters,
      sleeps: sleeps,
      weights: weights,
    );

    final dailyProgress = goalsVm.selectedDate == _selectedDate
        ? goalsVm.dailyGoalProgress
        : goalsVm.dailyGoalProgress;

    return ListView(
      padding: const EdgeInsets.all(AppDimensions.screenPadding),
      children: [
        // Header & Date Navigation
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dashboard',
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: AppDimensions.space4),
                        Text(
                          '$greeting, $displayName',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppDimensions.space4),
                        Text(
                          isGuest
                              ? 'Guest preview mode (local fictional data)'
                              : 'Today: ${settingsVm?.formatIsoDate(todayStr) ?? todayStr}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!isGuest)
                    SyncStatusIndicator(
                      status: syncError != null
                          ? SyncStatus.error
                          : (anyPending
                                ? SyncStatus.pending
                                : (anyCache
                                      ? SyncStatus.offline
                                      : SyncStatus.synchronised)),
                    ),
                ],
              ),
              const SizedBox(height: AppDimensions.space12),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous day',
                    onPressed: () => _shiftDate(-1, goalsVm),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      settingsVm?.formatIsoDate(_selectedDate) ?? _selectedDate,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next day',
                    onPressed: _selectedDate == todayStr
                        ? null
                        : () => _shiftDate(1, goalsVm),
                    icon: const Icon(Icons.chevron_right),
                  ),
                  if (_selectedDate != todayStr)
                    TextButton(
                      onPressed: () => _changeDate(todayStr, goalsVm),
                      child: const Text('Today'),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (isGuest && goalsVm.guestDemo != null) ...[
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goalsVm.guestDemo!.label,
                  style: theme.textTheme.titleMedium!.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  goalsVm.guestDemo!.disclaimer,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
        if (moduleError != null) ...[
          const SizedBox(height: AppDimensions.space12),
          ErrorStateWidget(
            title: 'Some data could not refresh',
            message: moduleError,
            onRetry: () {
              workoutVm.load();
              nutritionVm.load();
              waterVm.load();
              sleepVm.load();
              weightVm.load();
              goalsVm.load();
            },
          ),
        ],
        const SizedBox(height: AppDimensions.space12),
        // Daily Goal Progress Integration
        DailyGoalProgressWidget(
          summary: dailyProgress,
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.goals),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Quick Add Button
        AppButton(
          label: 'Quick Add',
          icon: Icons.add_circle_outline,
          onPressed: () => QuickAddBottomSheet.show(
            context,
            isGuest: isGuest,
            onSelectTab: widget.onSelectTab,
            onAddMeal: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MealRecordEditorScreen(),
                ),
              );
            },
            onAddWater: () =>
                Navigator.of(context).pushNamed(AppRoutes.waterDashboard),
            onAddSleep: () {
              showDialog<void>(
                context: context,
                builder: (_) => SleepRecordEditorDialog(vm: sleepVm),
              );
            },
            onAddWeight: () {
              showDialog<void>(
                context: context,
                builder: (_) => WeightRecordEditorDialog(vm: weightVm),
              );
            },
          ),
        ),
        const SizedBox(height: AppDimensions.space16),
        // Workout Summary Card
        AppCard(
          onTap: () => widget.onSelectTab(1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.fitness_center, color: theme.colorScheme.primary),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: Text(
                      'Workout Summary',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                '${workoutSummary.completedCount} completed · ${workoutSummary.totalDurationMinutes} min · ${workoutSummary.scheduledCount} scheduled',
                style: theme.textTheme.bodyMedium,
              ),
              if (workoutSummary.upcomingPlanName != null) ...[
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Upcoming: ${workoutSummary.upcomingPlanName}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Nutrition Summary Card
        AppCard(
          onTap: () => widget.onSelectTab(2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.restaurant_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: Text(
                      'Nutrition Summary',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                nutritionSummary.mealCount == 0
                    ? 'No meals logged for $_selectedDate'
                    : '${nutritionSummary.caloriesKcal.toStringAsFixed(0)} kcal · P ${nutritionSummary.proteinG.toStringAsFixed(0)}g · C ${nutritionSummary.carbsG.toStringAsFixed(0)}g · F ${nutritionSummary.fatG.toStringAsFixed(0)}g'
                          '${nutritionSummary.fibreG != null ? ' · Fibre ${nutritionSummary.fibreG!.toStringAsFixed(1)}g' : ''}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                nutritionSummary.calorieTarget != null
                    ? 'Target: ${nutritionSummary.calorieTarget!.toStringAsFixed(0)} kcal · Remaining: ${(nutritionSummary.remainingCalories ?? 0).toStringAsFixed(0)} kcal'
                    : 'Calorie target not configured',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Water Summary Card with quick-add
        AppCard(
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.waterDashboard),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.water_drop_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: Text(
                      'Water Intake',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                '$waterTotalMl ml'
                '${waterTargetMl != null ? ' / $waterTargetMl ml (${((waterTotalMl / waterTargetMl) * 100).toStringAsFixed(0)}%)' : ' (No daily target)'}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space8),
              Wrap(
                spacing: AppDimensions.space8,
                runSpacing: AppDimensions.space8,
                children: [
                  ActionChip(
                    label: const Text('+250 ml'),
                    onPressed: () async {
                      if (!await _requireAuth(context, isGuest)) return;
                      await waterVm.quickAdd(250);
                    },
                  ),
                  ActionChip(
                    label: const Text('+500 ml'),
                    onPressed: () async {
                      if (!await _requireAuth(context, isGuest)) return;
                      await waterVm.quickAdd(500);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Sleep Summary Card
        AppCard(
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.sleepDashboard),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.bedtime_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: Text(
                      'Sleep Summary',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                sleepSummary.sessionCount == 0
                    ? 'No sleep recorded for $_selectedDate'
                    : '${SleepCalculator.formatDuration(sleepSummary.totalMinutes)}'
                          '${latestSleep?.sleepQuality != null ? ' · Quality ${latestSleep!.sleepQuality}/5 (${SleepCalculator.qualityLabel(latestSleep.sleepQuality)})' : ''}',
                style: theme.textTheme.bodyMedium,
              ),
              if (sleepSummary.targetMinutes != null) ...[
                const SizedBox(height: AppDimensions.space4),
                Text(
                  sleepSummary.goalReached
                      ? 'Sleep goal reached (${SleepCalculator.formatDuration(sleepSummary.targetMinutes!)})'
                      : 'Target: ${SleepCalculator.formatDuration(sleepSummary.targetMinutes!)} · Remaining: ${SleepCalculator.formatDuration(sleepSummary.remainingMinutes ?? 0)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Weight & BMI Summary Card
        AppCard(
          onTap: () => widget.onSelectTab(3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.monitor_weight_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: Text(
                      'Weight & BMI',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              if (weightSummary.latestRecord == null)
                const Text('No weight records recorded yet')
              else ...[
                Text(
                  '${weightSummary.latestRecord!.weightKg.toStringAsFixed(1)} kg'
                  ' (${weightSummary.hasRecordOnSelectedDate ? 'recorded $_selectedDate' : 'latest ${weightSummary.latestRecord!.recordDate}'})'
                  '${weightSummary.bmi != null ? ' · BMI ${weightSummary.bmi!.toStringAsFixed(1)} (${weightSummary.bmiCategory})' : ''}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (weightSummary.targetWeightKg != null) ...[
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Target Weight: ${weightSummary.targetWeightKg!.toStringAsFixed(1)} kg',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Adult BMI screening indicator only; not a medical diagnosis.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // 7-Day Weekly Overview
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Weekly Overview (7D)', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              Text(
                'Workouts: ${weeklyDays.fold<int>(0, (s, d) => s + d.completedWorkouts)} sessions (${weeklyDays.fold<int>(0, (s, d) => s + d.workoutMinutes)} min)',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                () {
                  final calDays = weeklyDays
                      .where((d) => d.caloriesKcal != null)
                      .toList();
                  if (calDays.isEmpty) return 'Nutrition: No recorded days';
                  final avg =
                      calDays.fold<double>(0.0, (s, d) => s + d.caloriesKcal!) /
                      calDays.length;
                  return 'Nutrition avg: ${avg.toStringAsFixed(0)} kcal (${calDays.length} recorded days)';
                }(),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                () {
                  final waterDays = weeklyDays
                      .where((d) => d.waterMl != null)
                      .toList();
                  if (waterDays.isEmpty) return 'Hydration: No recorded days';
                  final avg =
                      waterDays.fold<int>(0, (s, d) => s + d.waterMl!) /
                      waterDays.length;
                  return 'Hydration avg: ${avg.toStringAsFixed(0)} ml (${waterDays.length} recorded days)';
                }(),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                () {
                  final sleepDays = weeklyDays
                      .where((d) => d.sleepMinutes != null)
                      .toList();
                  if (sleepDays.isEmpty) return 'Sleep: No recorded days';
                  final avg =
                      sleepDays.fold<int>(0, (s, d) => s + d.sleepMinutes!) /
                      sleepDays.length;
                  return 'Sleep avg: ${SleepCalculator.formatDuration(avg.round())} (${sleepDays.length} recorded days)';
                }(),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.space12),
        // Recent Activity
        Text('Recent Activity', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppDimensions.space8),
        if (recentActivity.isEmpty)
          const EmptyStateWidget(
            icon: Icons.timeline_outlined,
            title: 'No recent activity',
            description:
                'Tap Quick Add to log a workout, meal, water intake, sleep session, or weight record.',
          )
        else
          for (final item in recentActivity) ...[
            AppCard(
              onTap: () {
                switch (item.type) {
                  case DashboardActivityType.workout:
                    widget.onSelectTab(1);
                  case DashboardActivityType.meal:
                    widget.onSelectTab(2);
                  case DashboardActivityType.water:
                    Navigator.of(context).pushNamed(AppRoutes.waterDashboard);
                  case DashboardActivityType.sleep:
                    Navigator.of(context).pushNamed(AppRoutes.sleepDashboard);
                  case DashboardActivityType.weight:
                    widget.onSelectTab(3);
                }
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item.type.label}: ${item.title}',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppDimensions.space4),
                        Text(
                          '${item.valueLabel} · ${item.date}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
          ],
      ],
    );
  }
}
