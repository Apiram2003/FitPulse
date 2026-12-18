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
import '../models/hydration_calculator.dart';
import '../models/water_record.dart';
import '../viewmodels/water_viewmodel.dart';
import '../widgets/water_intake_chart.dart';
import 'water_history_screen.dart';

/// Water Intake Dashboard displaying daily hydration progress, quick-add
/// presets, custom amount, custom bottle, daily goal, 7D/30D charts, and
/// recent water records.
class WaterDashboardScreen extends StatelessWidget {
  const WaterDashboardScreen({super.key});

  Future<bool> _requireAuthenticated(
    BuildContext context,
    WaterViewModel vm,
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

  Future<void> _pickDate(BuildContext context, WaterViewModel vm) async {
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

  Future<void> _openCustomAmount(
    BuildContext context,
    WaterViewModel vm, {
    WaterRecord? existing,
  }) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    final now = DateTime.now();
    final base =
        FitPulseDateTime.tryParseLocalDate(vm.selectedDate) ?? now;
    await showDialog<void>(
      context: context,
      builder: (_) => WaterRecordEditorDialog(
        vm: vm,
        existing: existing,
        initialDate: DateTime(
          base.year,
          base.month,
          base.day,
          now.hour,
          now.minute,
        ),
      ),
    );
  }

  Future<void> _openBottleDialog(
    BuildContext context,
    WaterViewModel vm,
  ) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _CustomBottleDialog(vm: vm),
    );
  }

  Future<void> _openGoalDialog(
    BuildContext context,
    WaterViewModel vm,
  ) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _WaterGoalDialog(vm: vm),
    );
  }

  Future<void> _deleteRecord(
    BuildContext context,
    WaterViewModel vm,
    WaterRecord record,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete water record?',
      message: 'Delete ${record.quantityMl} ml recorded on ${record.recordDate}?',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await vm.deleteWaterRecord(record.recordId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<WaterViewModel>();

    if (vm.isLoading && vm.records.isEmpty && vm.guestDemo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Water Intake')),
        body: const LoadingStateWidget(message: 'Loading water intake data'),
      );
    }
    if (vm.errorMessage != null && vm.records.isEmpty && !vm.isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('Water Intake')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: ErrorStateWidget(
              title: 'Unable to load water records',
              message: vm.errorMessage!,
              onRetry: vm.load,
            ),
          ),
        ),
      );
    }

    final isGuest = vm.isGuest;
    final todayKey = FitPulseDateTime.formatLocalDate(DateTime.now());
    final day = vm.selectedDaySummary;
    final recent = vm.recordsForSelectedDate;

    return Scaffold(
      appBar: AppBar(title: const Text('Water Intake')),
      body: ListView(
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
                    'Sample Intake: ${vm.guestDemo!.summary.dailyWaterMl + vm.guestDemoAddedMl} / ${vm.guestDemo!.summary.dailyWaterTargetMl} ml (fictional)',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  LinearProgressIndicator(
                    value: ((vm.guestDemo!.summary.dailyWaterMl +
                                vm.guestDemoAddedMl) /
                            vm.guestDemo!.summary.dailyWaterTargetMl)
                        .clamp(0.0, 1.0),
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Wrap(
                    spacing: AppDimensions.space8,
                    runSpacing: AppDimensions.space8,
                    children: [
                      ActionChip(
                        label: const Text('Try +250 ml (Demo)'),
                        onPressed: () => vm.addGuestDemoWater(250),
                      ),
                    ],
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
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppDimensions.space8,
                        ),
                        child: Column(
                          children: [
                            Text(
                              vm.selectedDate == todayKey
                                  ? 'Today (${vm.selectedDate})'
                                  : vm.selectedDate,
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Daily Hydration Summary',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openGoalDialog(context, vm),
                        child: Text(
                          vm.dailyTargetMl != null
                              ? 'Update Goal'
                              : 'Set Water Goal',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    '${day.totalMl} ml',
                    style: theme.textTheme.headlineMedium!.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  if (day.targetMl != null) ...[
                    Text(
                      'Goal: ${day.targetMl} ml · Remaining: ${day.remainingMl} ml · Completion: ${day.completionPercent!.toStringAsFixed(1)}%',
                    ),
                    const SizedBox(height: AppDimensions.space8),
                    LinearProgressIndicator(value: day.cappedProgress),
                    if (day.goalReached) ...[
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Daily water goal reached!',
                        style: theme.textTheme.labelLarge!.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ] else
                    Text(
                      'Daily water goal: Not configured yet',
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    HydrationCalculator.disclaimer,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
          ],
          Text('Quick Add Water', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppDimensions.space8),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              for (final ml in HydrationCalculator.quickAddPresetsMl)
                AppButton(
                  label: '+$ml ml',
                  variant: AppButtonVariant.outlined,
                  onPressed: vm.isSaving
                      ? null
                      : () async {
                          if (!await _requireAuthenticated(context, vm)) return;
                          await vm.quickAdd(ml);
                        },
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              AppButton(
                label: 'Custom Amount',
                onPressed: () => _openCustomAmount(context, vm),
              ),
              AppButton(
                label: vm.customBottleMl != null
                    ? 'Log Bottle (${vm.customBottleMl} ml)'
                    : 'Log Bottle',
                variant: AppButtonVariant.outlined,
                onPressed: () async {
                  if (!await _requireAuthenticated(context, vm) ||
                      !context.mounted) {
                    return;
                  }
                  if (vm.customBottleMl == null) {
                    await _openBottleDialog(context, vm);
                  } else {
                    await vm.logCustomBottle();
                  }
                },
              ),
              AppButton(
                label: vm.customBottleMl != null
                    ? 'Bottle (${vm.customBottleMl} ml)'
                    : 'Set Bottle',
                variant: AppButtonVariant.outlined,
                onPressed: () => _openBottleDialog(context, vm),
              ),
              AppButton(
                label: 'Water History',
                variant: AppButtonVariant.outlined,
                onPressed: () async {
                  if (!await _requireAuthenticated(context, vm) ||
                      !context.mounted) {
                    return;
                  }
                  await Navigator.of(context).pushNamed(AppRoutes.waterHistory);
                },
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space16),
          if (!isGuest) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hydration Progress', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  Wrap(
                    spacing: AppDimensions.space8,
                    runSpacing: AppDimensions.space8,
                    children: [
                      FilterChip(
                        label: const Text('7D'),
                        selected: vm.chartDays == 7,
                        onSelected: (_) => vm.setChartDays(7),
                      ),
                      FilterChip(
                        label: const Text('30D'),
                        selected: vm.chartDays == 30,
                        onSelected: (_) => vm.setChartDays(30),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  WaterIntakeChart(
                    summary: vm.chartSummary,
                    targetMl: vm.dailyTargetMl,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            Text(
              'Records for ${vm.selectedDate}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppDimensions.space8),
            if (recent.isEmpty)
              const EmptyStateWidget(
                icon: Icons.water_drop_outlined,
                title: 'No water records for this date',
                description:
                    'Use Quick Add, Custom Amount, or Log Bottle to record water intake.',
              )
            else
              for (final r in recent)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                  child: AppCard(
                    onTap: () => _openCustomAmount(context, vm, existing: r),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r.quantityMl} ml · ${FitPulseDateTime.formatLocalTime(r.recordedAt)}',
                                style: theme.textTheme.titleSmall,
                              ),
                              if (r.notes != null && r.notes!.isNotEmpty)
                                Text(
                                  r.notes!,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        if (r.syncMetadata?.hasPendingWrites == true)
                          const Padding(
                            padding: EdgeInsets.only(
                              right: AppDimensions.space8,
                            ),
                            child: SyncStatusIndicator(
                              status: SyncStatus.pending,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Delete water record',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteRecord(context, vm, r),
                        ),
                      ],
                    ),
                  ),
                ),
          ] else ...[
            const EmptyStateWidget(
              icon: Icons.lock_outline,
              title: 'Personal water tracking requires an account',
              description:
                  'Sign in or create an account to save water records, goals, and bottle settings.',
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomBottleDialog extends StatefulWidget {
  const _CustomBottleDialog({required this.vm});

  final WaterViewModel vm;

  @override
  State<_CustomBottleDialog> createState() => _CustomBottleDialogState();
}

class _CustomBottleDialogState extends State<_CustomBottleDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final b = widget.vm.customBottleMl;
    _ctrl = TextEditingController(text: b == null ? '' : b.toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Custom Bottle Capacity (ml)'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Bottle capacity (ml)',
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
            final parsed = int.tryParse(_ctrl.text.trim());
            if (parsed == null ||
                parsed <= 0 ||
                parsed > WaterViewModel.maxBottleCapacityMl) {
              setState(
                () => _error =
                    'Enter a valid bottle capacity (1–5,000 ml).',
              );
              return;
            }
            await widget.vm.setCustomBottleMl(parsed);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _WaterGoalDialog extends StatefulWidget {
  const _WaterGoalDialog({required this.vm});

  final WaterViewModel vm;

  @override
  State<_WaterGoalDialog> createState() => _WaterGoalDialogState();
}

class _WaterGoalDialogState extends State<_WaterGoalDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final g = widget.vm.dailyTargetMl;
    _ctrl = TextEditingController(text: g == null ? '' : g.toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily Water Goal (ml)'),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Daily target (ml)',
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
            final parsed = int.tryParse(_ctrl.text.trim());
            if (parsed == null ||
                parsed <= 0 ||
                parsed > WaterViewModel.maxDailyTargetMl) {
              setState(
                () => _error = 'Enter a valid target (1–15,000 ml).',
              );
              return;
            }
            try {
              await widget.vm.saveDailyTargetMl(parsed);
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
