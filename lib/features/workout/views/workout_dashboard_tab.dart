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
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/workout_plan.dart';
import '../viewmodels/workout_viewmodel.dart';
import 'active_workout_screen.dart';
import 'workout_plan_editor_screen.dart';

/// Functional Workout Dashboard tab replacing the M04/M07.1 placeholder.
class WorkoutDashboardTab extends StatefulWidget {
  const WorkoutDashboardTab({super.key});

  @override
  State<WorkoutDashboardTab> createState() => _WorkoutDashboardTabState();
}

class _WorkoutDashboardTabState extends State<WorkoutDashboardTab> {
  bool _weeklyView = false;

  Future<void> _requireAccount(BuildContext context) async {
    final choice = await GuestAccessDialog.show(context);
    if (!context.mounted) return;
    if (choice == GuestChoice.signIn) {
      await Navigator.of(context).pushNamed(AppRoutes.login);
    } else if (choice == GuestChoice.createAccount) {
      await Navigator.of(context).pushNamed(AppRoutes.registration);
    }
  }

  Future<void> _startPlan(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutPlan plan,
  ) async {
    try {
      final session = await vm.startSession(plan: plan);
      if (!context.mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(initialSession: session),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(vm.errorMessage ?? e.toString())));
    }
  }

  Future<void> _startQuickWorkout(
    BuildContext context,
    WorkoutViewModel vm,
  ) async {
    if (vm.isGuest) {
      await _requireAccount(context);
      return;
    }
    if (vm.activeSession != null) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) =>
              ActiveWorkoutScreen(initialSession: vm.activeSession!),
        ),
      );
      return;
    }
    if (vm.bundledExercises.isEmpty) return;
    final defaultEx = WorkoutPlanExercise.validated(
      exerciseId: vm.bundledExercises.first.exerciseId,
      name: vm.bundledExercises.first.name,
      trackingType: vm.bundledExercises.first.trackingType,
      targetSets: 3,
      targetReps: 10,
      targetWeightKg: 20,
      restSeconds: 60,
    );
    try {
      final session = await vm.startSession(
        standaloneName: 'Quick Workout',
        standaloneExercises: [defaultEx],
      );
      if (!context.mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(initialSession: session),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(vm.errorMessage ?? e.toString())));
    }
  }

  Future<void> _deletePlan(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutPlan plan,
  ) async {
    final confirmed = await ConfirmationDialog(
      title: 'Delete workout plan?',
      message:
          'Delete "${plan.workoutName}"? Historical workout sessions are preserved.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!confirmed || !context.mounted) return;
    await vm.deleteWorkoutPlan(plan.planId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<WorkoutViewModel>();

    if (vm.errorMessage != null && vm.bundledExercises.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: ErrorStateWidget(
            title: 'Unable to load workouts',
            message: vm.errorMessage!,
            onRetry: vm.load,
          ),
        ),
      );
    }

    final today = FitPulseDateTime.formatLocalDate(DateTime.now());
    final visiblePlans = _weeklyView
        ? vm.plans
        : vm.plans.where((p) => p.scheduledDate == today).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimensions.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.hasPendingWrites) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: SyncStatusIndicator(status: SyncStatus.pending),
            ),
            const SizedBox(height: AppDimensions.space12),
          ],
          if (vm.isGuest && vm.guestDemo != null) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vm.guestDemo!.label, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Weekly sample: ${vm.guestDemo!.summary.weeklyWorkoutsCompleted}/${vm.guestDemo!.summary.weeklyWorkoutTarget} workouts · Sign in to save your own workouts.',
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
          ] else ...[
            AppCard(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppDimensions.space16,
                runSpacing: AppDimensions.space8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Completed', style: theme.textTheme.labelMedium),
                      Text(
                        '${vm.completedWorkoutsCount}',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Today's Plans", style: theme.textTheme.labelMedium),
                      Text(
                        '${vm.todaysPlans.length}',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Upcoming', style: theme.textTheme.labelMedium),
                      Text(
                        '${vm.upcomingPlans.length}',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
          ],
          if (vm.activeSession != null) ...[
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active Session',
                          style: theme.textTheme.labelMedium,
                        ),
                        Text(
                          vm.activeSession!.workoutName,
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => ActiveWorkoutScreen(
                          initialSession: vm.activeSession!,
                        ),
                      ),
                    ),
                    child: const Text('Resume'),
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
              ActionChip(
                avatar: const Icon(Icons.fitness_center, size: 18),
                label: const Text('Exercise Library'),
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.exerciseLibrary),
              ),
              ActionChip(
                avatar: const Icon(Icons.view_list, size: 18),
                label: const Text('Workout Templates'),
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.workoutTemplates),
              ),
              ActionChip(
                avatar: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Create Workout Plan'),
                onPressed: () async {
                  if (vm.isGuest) {
                    await _requireAccount(context);
                    return;
                  }
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const WorkoutPlanEditorScreen(),
                    ),
                  );
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.play_arrow, size: 18),
                label: const Text('Start Workout'),
                onPressed: () => _startQuickWorkout(context, vm),
              ),
              ActionChip(
                avatar: const Icon(Icons.history, size: 18),
                label: const Text('Workout History'),
                onPressed: () async {
                  if (vm.isGuest) {
                    await _requireAccount(context);
                    return;
                  }
                  await Navigator.of(context)
                      .pushNamed(AppRoutes.workoutHistory);
                },
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sectionGap),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              Text('Workout plans', style: theme.textTheme.titleLarge),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Today')),
                  ButtonSegment(value: true, label: Text('All')),
                ],
                selected: {_weeklyView},
                onSelectionChanged: (s) =>
                    setState(() => _weeklyView = s.first),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          if (vm.isGuest)
            const EmptyStateWidget(
              icon: Icons.lock_outline,
              title: 'Personal workout plans',
              description: 'Sign in to create and schedule workout plans.',
            )
          else if (visiblePlans.isEmpty)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _weeklyView
                        ? 'No workout plans yet.'
                        : 'No workout plans scheduled for today.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  AppButton(
                    label: 'Create Workout Plan',
                    onPressed: () => Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => const WorkoutPlanEditorScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final plan in visiblePlans) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            plan.workoutName,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (plan.syncMetadata?.hasPendingWrites == true)
                          const SyncStatusIndicator(status: SyncStatus.pending),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.space4),
                    Text(
                      '${plan.scheduledDate} · ${plan.status} · ${plan.estimatedDurationMinutes} min · ${plan.exercises.length} exercises',
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.space8),
                    Wrap(
                      spacing: AppDimensions.space8,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => _startPlan(context, vm, plan),
                          child: const Text('Start'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  WorkoutPlanEditorScreen(existingPlan: plan),
                            ),
                          ),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: () =>
                              vm.copyWorkoutPlan(plan, scheduledDate: today),
                          child: const Text('Copy'),
                        ),
                        TextButton(
                          onPressed: () => _deletePlan(context, vm, plan),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.space12),
            ],
          if (!vm.isGuest && vm.recentSessions.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.space8),
            Text('Recent sessions', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppDimensions.space12),
            for (final s in vm.recentSessions) ...[
              AppCard(
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.workoutHistory),
                child: Text(
                  '${s.workoutName} · ${FitPulseDateTime.formatLocalDate(s.startedAt)} · ${s.status}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: AppDimensions.space8),
            ],
          ],
        ],
      ),
    );
  }
}
