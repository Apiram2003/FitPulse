import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/guest_access_dialog.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../goals/models/fitness_goal.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../../health/models/bmi_calculator.dart';
import '../../health/models/sleep_calculator.dart';
import '../../health/viewmodels/sleep_viewmodel.dart';
import '../../health/viewmodels/water_viewmodel.dart';
import '../../health/viewmodels/weight_viewmodel.dart';
import '../../nutrition/viewmodels/nutrition_viewmodel.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../../workout/viewmodels/workout_viewmodel.dart';
import '../models/analytics_models.dart';
import '../widgets/analytics_bar_chart.dart';

/// M08.1 Analytics and Progress Reports screen.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, this.isGuestOverride});

  final bool? isGuestOverride;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  AnalyticsDateRange _range = AnalyticsDateRange.fromPeriod(
    AnalyticsPeriod.days7,
  );
  bool _initializedPeriod = false;
  GoalCategory? _goalCategoryFilter;
  String? _rangeError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedPeriod) {
      _initializedPeriod = true;
      final settingsVm = context.read<SettingsViewModel?>();
      if (settingsVm != null) {
        _range = AnalyticsDateRange.fromPeriod(
          settingsVm.defaultAnalyticsPeriodEnum,
        );
      }
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
    );
    if (picked == null || !mounted) return;
    final err = AnalyticsDateRange.validateCustomRange(
      start: picked.start,
      end: picked.end,
      now: today,
    );
    if (err != null) {
      setState(() => _rangeError = err);
      return;
    }
    setState(() {
      _rangeError = null;
      _range = AnalyticsDateRange.custom(start: picked.start, end: picked.end);
    });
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

    final isGuest = widget.isGuestOverride ?? goalsVm.isGuest;
    final accountLabel = isGuest
        ? 'Guest (Fictional Sample)'
        : (auth?.profile?.fullName ?? auth?.user?.displayName ?? 'Authenticated User');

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
        weightVm.records.isEmpty;

    if (allInitialLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Analytics')),
        body: const LoadingStateWidget(message: 'Loading analytics'),
      );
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

    final sessions = isGuest
        ? (goalsVm.guestDemo?.workouts ?? const [])
        : workoutVm.sessions;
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

    final report = AnalyticsEngine.buildReportData(
      range: _range,
      accountLabel: accountLabel,
      isGuest: isGuest,
      isCachedIncomplete: anyCache || anyPending,
      sessions: sessions,
      meals: meals,
      weights: weights,
      waters: waters,
      sleeps: sleeps,
      goals: goalsVm.goals,
      history: goalsVm.historyEntries,
      profileHeightCm: isGuest ? 174.0 : auth?.profile?.heightCm,
      calorieTarget: goalsVm
          .activeGoalForMetric(GoalMetricType.calories)
          ?.targetValue,
      weightTargetKg:
          goalsVm.activeGoalForMetric(GoalMetricType.weightKg)?.targetValue ??
          weightVm.targetWeightKg,
      waterTargetMl: isGuest
          ? goalsVm
                .activeGoalForMetric(GoalMetricType.waterMl)
                ?.targetValue
                ?.round()
          : waterVm.dailyTargetMl,
      sleepTargetMinutes: isGuest
          ? goalsVm
                .activeGoalForMetric(GoalMetricType.sleepMinutes)
                ?.targetValue
                ?.round()
          : sleepVm.dailyTargetMinutes,
      goalCategoryFilter: _goalCategoryFilter,
    );

    final hasAnyData =
        report.workout.completedCount > 0 ||
        report.nutrition.mealCount > 0 ||
        report.weight.recordCount > 0 ||
        report.water.loggedDayCount > 0 ||
        report.sleep.recordedDayCount > 0 ||
        report.goals.snapshotCount > 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            tooltip: 'Progress Reports (PDF)',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              if (isGuest) {
                final choice = await GuestAccessDialog.show(context);
                if (!context.mounted || choice == GuestChoice.continueAsGuest) {
                  return;
                }
                Navigator.pushNamed(
                  context,
                  choice == GuestChoice.signIn
                      ? AppRoutes.login
                      : AppRoutes.registration,
                );
                return;
              }
              Navigator.pushNamed(context, AppRoutes.reports);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          // Period Selector
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Analytics Overview',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (!isGuest && (anyPending || anyCache))
                      SyncStatusIndicator(
                        status: anyPending
                            ? SyncStatus.pending
                            : SyncStatus.offline,
                      ),
                  ],
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  '${report.range.startDate} to ${report.range.endDate} (${report.range.dayCount} days)',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppDimensions.space8),
                Wrap(
                  spacing: AppDimensions.space8,
                  runSpacing: AppDimensions.space8,
                  children: [
                    for (final p in const [
                      AnalyticsPeriod.days7,
                      AnalyticsPeriod.days30,
                      AnalyticsPeriod.days90,
                    ])
                      ChoiceChip(
                        label: Text(p.label),
                        selected: _range.period == p,
                        onSelected: (_) => setState(() {
                          _rangeError = null;
                          _range = AnalyticsDateRange.fromPeriod(p);
                        }),
                      ),
                    ChoiceChip(
                      label: const Text('Custom'),
                      selected: _range.period == AnalyticsPeriod.custom,
                      onSelected: (_) => _pickCustomRange(),
                    ),
                  ],
                ),
                if (_rangeError != null) ...[
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    _rangeError!,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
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
          if (!isGuest && anyCache) ...[
            const SizedBox(height: AppDimensions.space8),
            Text(
              'Showing locally cached records; results may be incomplete until synchronised.',
              style: theme.textTheme.bodySmall!.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.space12),
          if (!hasAnyData)
            const EmptyStateWidget(
              icon: Icons.analytics_outlined,
              title: 'No analytics data in period',
              description:
                  'Log workouts, meals, water, sleep, or weight records to view analytics.',
            )
          else ...[
            // Period Comparisons
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Period Comparisons', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  for (final c in report.comparisons) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(c.label, style: theme.textTheme.bodyMedium),
                        ),
                        const SizedBox(width: AppDimensions.space8),
                        Flexible(
                          child: Text(
                            c.summaryText,
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.space4),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Workout Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Workout Analytics', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    'Completed: ${report.workout.completedCount} sessions · ${report.workout.totalDurationMinutes} min · Avg ${report.workout.averageDurationMinutes != null ? '${report.workout.averageDurationMinutes!.round()} min' : 'N/A'}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Frequency: ${report.workout.weeklyFrequency.toStringAsFixed(1)}/week · Strength volume: ${report.workout.strengthVolumeKg.toStringAsFixed(0)} kg'
                    '${report.workout.partiallyCompletedCount > 0 ? ' · ${report.workout.partiallyCompletedCount} partial excluded' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (report.workout.personalBestWeightKg != null) ...[
                    const SizedBox(height: AppDimensions.space4),
                    Text(
                      'Personal best weight: ${report.workout.personalBestWeightKg!.toStringAsFixed(1)} kg (${report.workout.personalBestExerciseName})',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppDimensions.space12),
                  AnalyticsBarChart(
                    title: 'Workout Duration',
                    unit: 'min',
                    series: {
                      for (final e
                          in report.workout.dailyDurationSeries.entries)
                        e.key: e.value?.toDouble(),
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Nutrition Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nutrition Analytics', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    report.nutrition.loggedDayCount == 0
                        ? 'No consumed meal records in period'
                        : 'Total: ${report.nutrition.totalCalories.toStringAsFixed(0)} kcal · Logged-day avg: ${report.nutrition.averageDailyCalories!.toStringAsFixed(0)} kcal (${report.nutrition.loggedDayCount} days)',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Macros: P ${report.nutrition.totalProteinG.toStringAsFixed(0)}g · C ${report.nutrition.totalCarbsG.toStringAsFixed(0)}g · F ${report.nutrition.totalFatG.toStringAsFixed(0)}g'
                    '${report.nutrition.totalFibreG != null ? ' · Fibre ${report.nutrition.totalFibreG!.toStringAsFixed(1)}g' : ' · Fibre N/A'}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    '4/4/9 Macro energy estimate: ${report.nutrition.macroEnergyKcal.toStringAsFixed(0)} kcal (separate from recorded calories)',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppDimensions.space12),
                  AnalyticsBarChart(
                    title: 'Daily Calories',
                    unit: 'kcal',
                    series: report.nutrition.dailyCalorieSeries,
                    targetValue: report.nutrition.calorieTarget,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Weight & BMI Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weight & BMI Analytics',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  if (report.weight.recordCount == 0)
                    const Text('No weight measurements in selected period')
                  else ...[
                    Text(
                      'Start: ${report.weight.startingWeightKg!.toStringAsFixed(1)} kg · Latest: ${report.weight.latestWeightKg!.toStringAsFixed(1)} kg'
                      '${report.weight.weightChangeKg != null ? ' · Change: ${report.weight.weightChangeKg! >= 0 ? '+' : ''}${report.weight.weightChangeKg!.toStringAsFixed(1)} kg' : ''}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (report.weight.latestBmi != null) ...[
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Latest BMI: ${report.weight.latestBmi!.toStringAsFixed(1)} (${report.weight.latestBmiCategory})',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppDimensions.space12),
                    AnalyticsBarChart(
                      title: 'Weight Trend',
                      unit: 'kg',
                      series: {
                        for (final p in report.weight.trendPoints)
                          p.date: p.weightKg,
                      },
                      targetValue: report.weight.weightTargetKg,
                    ),
                    const SizedBox(height: AppDimensions.space12),
                    AnalyticsBarChart(
                      title: 'BMI Trend',
                      unit: 'BMI',
                      series: {
                        for (final p in report.weight.trendPoints) p.date: p.bmi,
                      },
                    ),
                  ],
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    BmiCalculator.disclaimer,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Water Intake Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Water Intake Analytics',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    report.water.loggedDayCount == 0
                        ? 'No water records in period'
                        : 'Total: ${report.water.totalMl} ml · Logged-day avg: ${report.water.averageDailyMl!.round()} ml (${report.water.loggedDayCount} days)',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (report.water.achievedSnapshotDays != null) ...[
                    const SizedBox(height: AppDimensions.space4),
                    Text(
                      'Snapshot goal achieved days: ${report.water.achievedSnapshotDays}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppDimensions.space12),
                  AnalyticsBarChart(
                    title: 'Daily Water Intake',
                    unit: 'ml',
                    series: {
                      for (final e in report.water.dailySeries.entries)
                        e.key: e.value?.toDouble(),
                    },
                    targetValue: report.water.currentTargetMl?.toDouble(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Sleep Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sleep Analytics', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    report.sleep.recordedDayCount == 0
                        ? 'No sleep records in period'
                        : 'Total: ${SleepCalculator.formatDuration(report.sleep.totalMinutes)} · Recorded-day avg: ${SleepCalculator.formatDuration(report.sleep.averageDailyMinutes!.round())} (${report.sleep.recordedDayCount} days)',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (report.sleep.averageQuality != null) ...[
                    const SizedBox(height: AppDimensions.space4),
                    Text(
                      'Average user-reported quality: ${report.sleep.averageQuality!.toStringAsFixed(1)}/5 (subjective rating, not sleep stages)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppDimensions.space12),
                  AnalyticsBarChart(
                    title: 'Sleep Duration',
                    unit: 'min',
                    series: {
                      for (final e in report.sleep.dailySeries.entries)
                        e.key: e.value?.toDouble(),
                    },
                    targetValue: report.sleep.currentTargetMinutes?.toDouble(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            // Fitness Goal Analytics
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Goal Achievement Analytics',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Wrap(
                    spacing: AppDimensions.space8,
                    runSpacing: AppDimensions.space8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _goalCategoryFilter == null,
                        onSelected: (_) =>
                            setState(() => _goalCategoryFilter = null),
                      ),
                      for (final c in GoalCategory.values)
                        ChoiceChip(
                          label: Text(c.label),
                          selected: _goalCategoryFilter == c,
                          onSelected: (_) =>
                              setState(() => _goalCategoryFilter = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    report.goals.snapshotCount == 0
                        ? 'No historical goal snapshots in period (N/A)'
                        : 'Snapshots: ${report.goals.snapshotCount} · Achieved: ${report.goals.achievedCount} · In progress: ${report.goals.inProgressCount} · Not achieved: ${report.goals.notAchievedCount}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Goal history snapshots are client-calculated from historical target snapshots.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppDimensions.space12),
                  AnalyticsBarChart(
                    title: 'Daily Goal Progress History',
                    unit: '%',
                    series: report.goals.dailyProgressByDate,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
