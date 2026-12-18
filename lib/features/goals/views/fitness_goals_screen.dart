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
import '../models/fitness_goal.dart';
import '../models/goal_calculation_engine.dart';
import '../viewmodels/goals_viewmodel.dart';
import '../widgets/daily_goal_progress_widget.dart';

/// Central Fitness Goals dashboard screen (M07.7).
class FitnessGoalsScreen extends StatelessWidget {
  const FitnessGoalsScreen({super.key});

  Future<bool> _requireAuthenticated(
    BuildContext context,
    GoalsViewModel vm,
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

  Future<void> _openEditor(
    BuildContext context,
    GoalsViewModel vm, {
    FitnessGoal? existing,
  }) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => GoalEditorDialog(vm: vm, existing: existing),
    );
  }

  Future<void> _openHistory(BuildContext context, GoalsViewModel vm) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await Navigator.of(context).pushNamed(AppRoutes.goalHistory);
  }

  Future<void> _openGoalDetails(
    BuildContext context,
    GoalsViewModel vm,
    GoalProgressResult result,
  ) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    final goal = result.goal;
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(goal.goalName, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppDimensions.space8),
              Text(
                '${goal.category.label} · ${goal.metricType.label} · ${goal.frequency.label}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Status: ${goal.status.label} · Achievement: ${result.status.label}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Actual: ${result.actualValue != null ? _formatValue(result.actualValue!, goal.unit) : 'No records'}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Target: ${_formatTarget(goal)}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Date range: ${goal.startDate}${goal.endDate != null ? ' to ${goal.endDate}' : ' (ongoing)'}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppDimensions.space16),
              Wrap(
                spacing: AppDimensions.space8,
                runSpacing: AppDimensions.space8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetCtx).pop();
                      await _openEditor(context, vm, existing: goal);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  if (goal.status == GoalStatus.active)
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await vm.setGoalStatus(goal, GoalStatus.paused);
                      },
                      icon: const Icon(Icons.pause_circle_outline),
                      label: const Text('Pause'),
                    ),
                  if (goal.status == GoalStatus.paused)
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await vm.setGoalStatus(goal, GoalStatus.active);
                      },
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('Resume'),
                    ),
                  if (goal.status != GoalStatus.completed)
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await vm.setGoalStatus(goal, GoalStatus.completed);
                      },
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Complete'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetCtx).pop();
                      final ok = await ConfirmationDialog(
                        title: 'Delete goal?',
                        message: 'Delete "${goal.goalName}"?',
                        confirmLabel: 'Delete',
                        destructive: true,
                      ).show(context);
                      if (ok && context.mounted) {
                        await vm.deleteGoal(goal.goalId);
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete goal'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatValue(double v, String unit) {
    final text = v == v.roundToDouble()
        ? v.round().toString()
        : v.toStringAsFixed(1);
    return '$text $unit';
  }

  static String _formatTarget(FitnessGoal goal) {
    if (goal.comparisonType == GoalComparisonType.range) {
      return '${_formatValue(goal.minimumTarget ?? 0, '')}..${_formatValue(goal.maximumTarget ?? 0, goal.unit)}';
    }
    return '${goal.comparisonType.label} ${_formatValue(goal.targetValue ?? 0, goal.unit)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<GoalsViewModel>();

    if (vm.isLoading && vm.goals.isEmpty && vm.guestDemo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Fitness Goals')),
        body: const LoadingStateWidget(message: 'Loading fitness goals'),
      );
    }

    if (vm.errorMessage != null && vm.goals.isEmpty && !vm.isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('Fitness Goals')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: ErrorStateWidget(
              title: 'Unable to load fitness goals',
              message: vm.errorMessage!,
              onRetry: vm.load,
            ),
          ),
        ),
      );
    }

    final dailySummary = vm.dailyGoalProgress;
    final active = vm.activeGoals;
    final paused = vm.pausedGoals;
    final completed = vm.completedGoals;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness Goals'),
        actions: [
          IconButton(
            tooltip: 'Goal History',
            onPressed: () => _openHistory(context, vm),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          if (vm.isGuest && vm.guestDemo != null) ...[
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
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
          ],
          if (!vm.isGuest &&
              (vm.hasPendingWrites || vm.isFromCache || vm.syncMessage != null))
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.space12),
              child: SyncStatusIndicator(
                status: vm.syncMessage != null
                    ? SyncStatus.error
                    : (vm.hasPendingWrites
                          ? SyncStatus.pending
                          : SyncStatus.offline),
              ),
            ),
          DailyGoalProgressWidget(summary: dailySummary),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              AppButton(
                label: 'Add Goal',
                icon: Icons.add_task,
                onPressed: () => _openEditor(context, vm),
              ),
              OutlinedButton.icon(
                onPressed: () => _openHistory(context, vm),
                icon: const Icon(Icons.history),
                label: const Text('Goal History'),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: vm.categoryFilter == null,
                onSelected: (_) => vm.setCategoryFilter(null),
              ),
              for (final cat in GoalCategory.values)
                ChoiceChip(
                  label: Text(cat.label),
                  selected: vm.categoryFilter == cat,
                  onSelected: (_) => vm.setCategoryFilter(cat),
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space16),
          if (vm.filteredGoals.isEmpty)
            const EmptyStateWidget(
              icon: Icons.flag_outlined,
              title: 'No goals configured',
              description:
                  'Tap Add Goal to create a personal fitness, nutrition, hydration, sleep, or weight target.',
            )
          else ...[
            if (active.isNotEmpty) ...[
              Text('Active Goals', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final g in active) _buildGoalCard(context, vm, g),
            ],
            if (paused.isNotEmpty) ...[
              const SizedBox(height: AppDimensions.space8),
              Text('Paused Goals', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final g in paused) _buildGoalCard(context, vm, g),
            ],
            if (completed.isNotEmpty) ...[
              const SizedBox(height: AppDimensions.space8),
              Text('Completed Goals', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final g in completed) _buildGoalCard(context, vm, g),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildGoalCard(
    BuildContext context,
    GoalsViewModel vm,
    FitnessGoal goal,
  ) {
    final theme = Theme.of(context);
    final result = vm.evaluateGoal(goal);
    final pct = result.rawProgressPercentage;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.space8),
      child: AppCard(
        onTap: () => _openGoalDetails(context, vm, result),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    goal.goalName,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Text(
                  result.status.label,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: result.isAchieved
                        ? theme.colorScheme.primary
                        : theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space4),
            Text(
              '${goal.category.label} · ${goal.frequency.label} · ${goal.status.label}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppDimensions.space8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Current: ${result.actualValue != null ? _formatValue(result.actualValue!, goal.unit) : 'No records'}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Text(
                  pct != null ? '${pct.toStringAsFixed(0)}%' : 'N/A',
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space4),
            LinearProgressIndicator(value: result.clampedProgress),
            const SizedBox(height: AppDimensions.space4),
            Text(
              'Target: ${_formatTarget(goal)}',
              style: theme.textTheme.bodySmall,
            ),
            if (goal.hasPendingWrites || goal.isFromCache) ...[
              const SizedBox(height: AppDimensions.space4),
              SyncStatusIndicator(
                status: goal.hasPendingWrites
                    ? SyncStatus.pending
                    : SyncStatus.offline,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dialog for creating or editing a [FitnessGoal].
class GoalEditorDialog extends StatefulWidget {
  const GoalEditorDialog({super.key, required this.vm, this.existing});

  final GoalsViewModel vm;
  final FitnessGoal? existing;

  @override
  State<GoalEditorDialog> createState() => _GoalEditorDialogState();
}

class _GoalEditorDialogState extends State<GoalEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _startValCtrl;
  late GoalCategory _category;
  late GoalMetricType _metricType;
  late GoalComparisonType _comparisonType;
  late GoalFrequency _frequency;
  late String _startDate;
  String? _endDate;
  bool _reminderEnabled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl = TextEditingController(text: e.goalName);
      _targetCtrl = TextEditingController(
        text: e.targetValue?.toString() ?? '',
      );
      _minCtrl = TextEditingController(
        text: e.minimumTarget?.toString() ?? '',
      );
      _maxCtrl = TextEditingController(
        text: e.maximumTarget?.toString() ?? '',
      );
      _startValCtrl = TextEditingController(
        text: e.startingValue?.toString() ?? '',
      );
      _category = e.category;
      _metricType = e.metricType;
      _comparisonType = e.comparisonType;
      _frequency = e.frequency;
      _startDate = e.startDate;
      _endDate = e.endDate;
      _reminderEnabled = e.reminderEnabled;
    } else {
      _nameCtrl = TextEditingController();
      _targetCtrl = TextEditingController(text: '30');
      _minCtrl = TextEditingController();
      _maxCtrl = TextEditingController();
      _startValCtrl = TextEditingController();
      _category = GoalCategory.workout;
      _metricType = GoalMetricType.workoutDurationMinutes;
      _comparisonType = GoalComparisonType.minimum;
      _frequency = GoalFrequency.daily;
      _startDate = FitPulseDateTime.formatLocalDate(DateTime.now());
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _startValCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final target = double.tryParse(_targetCtrl.text.trim());
    final minT = double.tryParse(_minCtrl.text.trim());
    final maxT = double.tryParse(_maxCtrl.text.trim());
    final startV = _startValCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(_startValCtrl.text.trim());

    final err = FitnessGoal.validate(
      goalName: _nameCtrl.text,
      category: _category,
      metricType: _metricType,
      comparisonType: _comparisonType,
      unit: _metricType.unit,
      startDate: _startDate,
      endDate: _endDate,
      targetValue: target,
      minimumTarget: minT,
      maximumTarget: maxT,
      startingValue: startV,
    );
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    final ok = widget.existing == null
        ? await widget.vm.createGoal(
            goalName: _nameCtrl.text,
            category: _category,
            metricType: _metricType,
            comparisonType: _comparisonType,
            frequency: _frequency,
            startDate: _startDate,
            endDate: _endDate,
            targetValue: target,
            minimumTarget: minT,
            maximumTarget: maxT,
            startingValue: startV,
            reminderEnabled: _reminderEnabled,
          )
        : await widget.vm.updateGoal(
            widget.existing!.copyWith(
              goalName: _nameCtrl.text.trim(),
              category: _category,
              metricType: _metricType,
              comparisonType: _comparisonType,
              unit: _metricType.unit,
              frequency: _frequency,
              startDate: _startDate,
              endDate: _endDate,
              clearEndDate: _endDate == null,
              targetValue: _comparisonType == GoalComparisonType.range
                  ? null
                  : target,
              clearTargetValue: _comparisonType == GoalComparisonType.range,
              minimumTarget: _comparisonType == GoalComparisonType.range
                  ? minT
                  : null,
              clearMinimumTarget: _comparisonType != GoalComparisonType.range,
              maximumTarget: _comparisonType == GoalComparisonType.range
                  ? maxT
                  : null,
              clearMaximumTarget: _comparisonType != GoalComparisonType.range,
              startingValue: startV,
              clearStartingValue: startV == null,
              reminderEnabled: _reminderEnabled,
            ),
          );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = widget.vm.errorMessage ?? 'Unable to save goal.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allowedMetrics = _category.allowedMetrics;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Create Goal' : 'Edit Goal'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Goal name',
                hintText: 'Daily Workout',
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<GoalCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in GoalCategory.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (c) {
                if (c == null) return;
                setState(() {
                  _category = c;
                  _metricType = c.allowedMetrics.first;
                  if (c == GoalCategory.weight) {
                    _frequency = GoalFrequency.longTerm;
                    _comparisonType = GoalComparisonType.target;
                  }
                  _error = null;
                });
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<GoalMetricType>(
              initialValue: allowedMetrics.contains(_metricType)
                  ? _metricType
                  : allowedMetrics.first,
              decoration: const InputDecoration(labelText: 'Metric'),
              items: [
                for (final m in allowedMetrics)
                  DropdownMenuItem(
                    value: m,
                    child: Text('${m.label} (${m.unit})'),
                  ),
              ],
              onChanged: (m) {
                if (m == null) return;
                setState(() {
                  _metricType = m;
                  _error = null;
                });
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<GoalComparisonType>(
              initialValue: _comparisonType,
              decoration: const InputDecoration(labelText: 'Comparison'),
              items: [
                for (final c in GoalComparisonType.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (c) {
                if (c == null) return;
                setState(() {
                  _comparisonType = c;
                  _error = null;
                });
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<GoalFrequency>(
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'Frequency'),
              items: [
                for (final f in GoalFrequency.values)
                  DropdownMenuItem(value: f, child: Text(f.label)),
              ],
              onChanged: (f) {
                if (f == null) return;
                setState(() {
                  _frequency = f;
                  _error = null;
                });
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            if (_comparisonType == GoalComparisonType.range) ...[
              TextField(
                controller: _minCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Minimum target (${_metricType.unit})',
                ),
              ),
              const SizedBox(height: AppDimensions.space8),
              TextField(
                controller: _maxCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Maximum target (${_metricType.unit})',
                ),
              ),
            ] else ...[
              TextField(
                controller: _targetCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Target (${_metricType.unit})',
                ),
              ),
            ],
            if (_category == GoalCategory.weight) ...[
              const SizedBox(height: AppDimensions.space8),
              TextField(
                controller: _startValCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Starting weight (kg, optional)',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppDimensions.space8),
              Text(
                _error!,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: widget.vm.isSaving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
