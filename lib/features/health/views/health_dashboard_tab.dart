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
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../goals/models/fitness_goal.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../models/bmi_calculator.dart';
import '../models/weight_record.dart';
import '../viewmodels/weight_viewmodel.dart';
import '../widgets/weight_trend_chart.dart';
import 'weight_history_screen.dart';

/// Health tab dashboard displaying Weight & BMI summary, height management,
/// progress chart, recent records, and Guest BMI access.
class HealthDashboardTab extends StatelessWidget {
  const HealthDashboardTab({super.key});

  Future<bool> _requireAuthenticated(
    BuildContext context,
    WeightViewModel vm,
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

  Future<void> _openHeightDialog(
    BuildContext context,
    WeightViewModel vm,
  ) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    final authSession = context.read<AuthSessionController?>();
    await showDialog<void>(
      context: context,
      builder: (_) => _HeightEditorDialog(
        vm: vm,
        onUpdateSessionHeight: authSession?.updateProfileHeight,
      ),
    );
  }

  Future<void> _openAddWeight(
    BuildContext context,
    WeightViewModel vm, {
    WeightRecord? existing,
  }) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    if (vm.profileHeightCm == null || vm.profileHeightCm! <= 0) {
      await _openHeightDialog(context, vm);
      if (!context.mounted ||
          vm.profileHeightCm == null ||
          vm.profileHeightCm! <= 0) {
        return;
      }
    }
    await showDialog<void>(
      context: context,
      builder: (_) => WeightRecordEditorDialog(vm: vm, existing: existing),
    );
  }

  Future<void> _deleteWeight(
    BuildContext context,
    WeightViewModel vm,
    WeightRecord record,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete weight record?',
      message:
          'Delete ${record.weightKg.toStringAsFixed(1)} kg recorded on ${record.recordDate}?',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await vm.deleteWeightRecord(record.recordId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<WeightViewModel>();

    if (vm.isLoading && vm.records.isEmpty && vm.guestDemo == null) {
      return const LoadingStateWidget(message: 'Loading health data');
    }
    if (vm.errorMessage != null && vm.records.isEmpty && !vm.isGuest) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: ErrorStateWidget(
            title: 'Unable to load weight records',
            message: vm.errorMessage!,
            onRetry: vm.load,
          ),
        ),
      );
    }

    final isGuest = vm.isGuest;
    final allSummary = vm.allTimeSummary;
    final windowed = vm.windowedSummary;
    final currentBmi = vm.currentBmi;
    final recent = allSummary.latestFirst.take(5).toList();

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
                  'Sample Weight: ${vm.guestDemo!.summary.latestWeightKg.toStringAsFixed(1)} kg · Height: ${vm.guestDemo!.summary.sampleHeightCm.toStringAsFixed(0)} cm (fictional)',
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
        if (vm.errorMessage != null && !isGuest) ...[
          AppCard(
            child: Text(
              vm.errorMessage!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
        ],
        if (!isGuest) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weight & BMI Summary',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  allSummary.latestRecord != null
                      ? 'Latest Weight: ${allSummary.latestRecord!.weightKg.toStringAsFixed(1)} kg (${allSummary.latestRecord!.recordDate})'
                      : 'Latest Weight: Not recorded yet',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppDimensions.space4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        vm.profileHeightCm != null && vm.profileHeightCm! > 0
                            ? 'Current Height: ${vm.profileHeightCm!.toStringAsFixed(1)} cm'
                            : 'Current Height: Not set',
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openHeightDialog(context, vm),
                      child: Text(
                        vm.profileHeightCm != null && vm.profileHeightCm! > 0
                            ? 'Update Height'
                            : 'Set Height',
                      ),
                    ),
                  ],
                ),
                Text(
                  currentBmi != null
                      ? 'Current BMI: ${currentBmi.formattedBmi} (${currentBmi.classification.label})'
                      : 'Current BMI: Unavailable',
                ),
                if (allSummary.previousRecord != null) ...[
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Previous Weight: ${allSummary.previousRecord!.weightKg.toStringAsFixed(1)} kg · Change: ${allSummary.weightChangeKg! >= 0 ? '+' : ''}${allSummary.weightChangeKg!.toStringAsFixed(1)} kg',
                  ),
                ],
                const SizedBox(height: AppDimensions.space4),
                Text(
                  () {
                    final goalWeight = context
                        .watch<GoalsViewModel?>()
                        ?.activeGoalForMetric(GoalMetricType.weightKg)
                        ?.targetValue;
                    final effectiveTarget = goalWeight ?? vm.targetWeightKg;
                    return effectiveTarget != null
                        ? 'Target Weight: ${effectiveTarget.toStringAsFixed(1)} kg'
                        : 'Target Weight: Not configured';
                  }(),
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  BmiCalculator.disclaimer,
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
              label: 'Add Weight',
              onPressed: () => _openAddWeight(context, vm),
            ),
            AppButton(
              label: 'BMI Calculator',
              variant: AppButtonVariant.outlined,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.bmiCalculator),
            ),
            AppButton(
              label: 'Weight History',
              variant: AppButtonVariant.outlined,
              onPressed: () async {
                if (!await _requireAuthenticated(context, vm) ||
                    !context.mounted) {
                  return;
                }
                await Navigator.of(context).pushNamed(AppRoutes.weightHistory);
              },
            ),
            AppButton(
              label: 'Water Intake',
              variant: AppButtonVariant.outlined,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.waterDashboard),
            ),
            AppButton(
              label: 'Sleep Tracking',
              variant: AppButtonVariant.outlined,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.sleepDashboard),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.space16),
        if (!isGuest) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Weight Progress', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                Wrap(
                  spacing: AppDimensions.space8,
                  runSpacing: AppDimensions.space8,
                  children: [
                    for (final entry in const <(int?, String)>[
                      (7, '7D'),
                      (30, '30D'),
                      (90, '90D'),
                      (null, 'All'),
                    ])
                      FilterChip(
                        label: Text(entry.$2),
                        selected: vm.daysWindow == entry.$1,
                        onSelected: (_) => vm.setDaysWindow(entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: AppDimensions.space8),
                WeightTrendChart(
                  recordsAsc: windowed.chronologicalAsc,
                  targetWeightKg: windowed.targetWeightKg,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space16),
          Text('Recent Weight Records', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppDimensions.space8),
          if (recent.isEmpty)
            const EmptyStateWidget(
              icon: Icons.monitor_weight_outlined,
              title: 'No weight records yet',
              description:
                  'Tap Add Weight to record your weight and track BMI progress.',
            )
          else
            for (final r in recent)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                child: AppCard(
                  onTap: () => _openAddWeight(context, vm, existing: r),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${r.weightKg.toStringAsFixed(1)} kg · ${r.recordDate} ${FitPulseDateTime.formatLocalTime(r.recordedAt)}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              r.historicalBmi != null
                                  ? 'BMI ${r.historicalBmi!.formattedBmi} (${r.historicalBmi!.classification.label})'
                                  : 'Historical BMI: Unavailable',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (r.syncMetadata?.hasPendingWrites == true)
                        const Padding(
                          padding: EdgeInsets.only(right: AppDimensions.space8),
                          child: SyncStatusIndicator(
                            status: SyncStatus.pending,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Delete weight',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteWeight(context, vm, r),
                      ),
                    ],
                  ),
                ),
              ),
        ] else ...[
          const EmptyStateWidget(
            icon: Icons.lock_outline,
            title: 'Personal weight tracking requires an account',
            description:
                'Sign in or create an account to save weight records and track BMI history.',
          ),
        ],
      ],
    );
  }
}

class _HeightEditorDialog extends StatefulWidget {
  const _HeightEditorDialog({
    required this.vm,
    this.onUpdateSessionHeight,
  });

  final WeightViewModel vm;
  final Future<void> Function(double heightCm)? onUpdateSessionHeight;

  @override
  State<_HeightEditorDialog> createState() => _HeightEditorDialogState();
}

class _HeightEditorDialogState extends State<_HeightEditorDialog> {
  late final TextEditingController _heightCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final h = widget.vm.profileHeightCm;
    _heightCtrl = TextEditingController(
      text: h == null ? '' : h.toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Profile Height (cm)'),
      content: TextField(
        controller: _heightCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Height (cm)',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final parsed = double.tryParse(_heightCtrl.text.trim());
            if (parsed == null ||
                !parsed.isFinite ||
                parsed <= 0 ||
                parsed > WeightRecord.maxHeightCm) {
              setState(
                () => _error = 'Enter a valid height between 1 and 300 cm.',
              );
              return;
            }
            try {
              await widget.vm.updateHeightCm(
                parsed,
                onUpdateSessionHeight: widget.onUpdateSessionHeight,
              );
              if (context.mounted) Navigator.of(context).pop();
            } catch (e) {
              if (context.mounted) {
                setState(
                  () => _error = widget.vm.errorMessage ?? e.toString(),
                );
              }
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
