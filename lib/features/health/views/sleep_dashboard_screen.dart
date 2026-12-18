import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/guest_access_dialog.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/sleep_calculator.dart';
import '../models/sleep_record.dart';
import '../viewmodels/sleep_viewmodel.dart';
import '../widgets/sleep_duration_chart.dart';

/// Sleep Tracking Dashboard screen (M07.6).
class SleepDashboardScreen extends StatefulWidget {
  const SleepDashboardScreen({super.key});

  @override
  State<SleepDashboardScreen> createState() => _SleepDashboardScreenState();
}

class _SleepDashboardScreenState extends State<SleepDashboardScreen> {
  int _chartDays = 7;

  Future<bool> _requireAuthenticated(
    BuildContext context,
    SleepViewModel vm,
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

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _openEditor(
    BuildContext context,
    SleepViewModel vm, {
    SleepRecord? existing,
  }) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => SleepRecordEditorDialog(vm: vm, existing: existing),
    );
  }

  Future<void> _openGoalDialog(BuildContext context, SleepViewModel vm) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _SleepGoalDialog(vm: vm),
    );
  }

  Future<void> _openHistory(BuildContext context, SleepViewModel vm) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
    await Navigator.of(context).pushNamed(AppRoutes.sleepHistory);
  }

  Future<void> _openGuestCalculator(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _GuestSleepCalculatorDialog(),
    );
  }

  Future<void> _openDetailsSheet(
    BuildContext context,
    SleepViewModel vm,
    SleepRecord record,
  ) async {
    if (!await _requireAuthenticated(context, vm) || !context.mounted) return;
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
              Text(
                'Sleep Record · ${record.sleepDate}',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppDimensions.space12),
              Text(
                'Duration: ${SleepCalculator.formatDuration(record.sleepDurationMinutes)} (${record.sleepDurationMinutes} min)',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Bedtime: ${_formatTime(record.bedtime)}  ·  Wake-up: ${_formatTime(record.wakeUpTime)}',
                style: theme.textTheme.bodyMedium,
              ),
              if (record.awakeDurationMinutes > 0) ...[
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Awake duration: ${record.awakeDurationMinutes} min',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppDimensions.space4),
              Text(
                'Quality: ${record.sleepQuality != null ? '${record.sleepQuality}/5 · ${SleepCalculator.qualityLabel(record.sleepQuality)}' : 'Not rated'}',
                style: theme.textTheme.bodyMedium,
              ),
              if (record.notes != null && record.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: AppDimensions.space8),
                Text('Notes: ${record.notes}', style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: AppDimensions.space16),
              Wrap(
                spacing: AppDimensions.space12,
                runSpacing: AppDimensions.space8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetCtx).pop();
                      await _openEditor(context, vm, existing: record);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetCtx).pop();
                      final ok = await ConfirmationDialog(
                        title: 'Delete sleep record?',
                        message:
                            'Delete ${SleepCalculator.formatDuration(record.sleepDurationMinutes)} recorded on ${record.sleepDate}?',
                        confirmLabel: 'Delete',
                        destructive: true,
                      ).show(context);
                      if (ok && context.mounted) {
                        await vm.deleteSleepRecord(record.recordId);
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete sleep record'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<SleepViewModel>();

    if (vm.isLoading && vm.records.isEmpty && vm.guestDemo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sleep Tracking')),
        body: const LoadingStateWidget(message: 'Loading sleep data'),
      );
    }

    if (vm.errorMessage != null && vm.records.isEmpty && !vm.isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sleep Tracking')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: ErrorStateWidget(
              title: 'Unable to load sleep records',
              message: vm.errorMessage!,
              onRetry: vm.load,
            ),
          ),
        ),
      );
    }

    final summary = vm.selectedDateSummary;
    final latest = summary.records.isNotEmpty
        ? summary.records.first
        : vm.latestRecord;
    final analytics = _chartDays == 7 ? vm.analytics7Days : vm.analytics30Days;
    final recent = vm.records.take(5).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sleep Tracking'),
        actions: [
          IconButton(
            tooltip: 'Sleep History',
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
                  const SizedBox(height: AppDimensions.space8),
                  OutlinedButton.icon(
                    onPressed: () => _openGuestCalculator(context),
                    icon: const Icon(Icons.calculate_outlined),
                    label: const Text('Try Sleep Calculator'),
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
          // Date Navigation Bar
          AppCard(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  onPressed: () => vm.shiftSelectedDate(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text('Selected Date', style: theme.textTheme.labelMedium),
                      Text(
                        vm.selectedDate,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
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
          // Daily Summary & Goal Progress Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sleep Summary',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  summary.sessionCount > 0
                      ? SleepCalculator.formatDuration(summary.totalMinutes)
                      : 'No sleep recorded',
                  style: theme.textTheme.headlineMedium,
                ),
                if (latest != null) ...[
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Bedtime: ${_formatTime(latest.bedtime)}  ·  Wake-up: ${_formatTime(latest.wakeUpTime)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  Row(
                    children: [
                      Icon(
                        Icons.star_outline,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: AppDimensions.space4),
                      Expanded(
                        child: Text(
                          latest.sleepQuality != null
                              ? 'Quality: ${latest.sleepQuality}/5 (${SleepCalculator.qualityLabel(latest.sleepQuality)})'
                              : 'Quality: Not rated',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppDimensions.space12),
                if (summary.targetMinutes != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Target: ${SleepCalculator.formatDuration(summary.targetMinutes!)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: AppDimensions.space8),
                      Text(
                        '${summary.completionPercentage!.toStringAsFixed(1)}%',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.space4),
                  LinearProgressIndicator(value: summary.clampedProgress),
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    summary.goalReached
                        ? 'Goal reached'
                        : 'Remaining: ${SleepCalculator.formatDuration(summary.remainingMinutes ?? 0)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ] else ...[
                  Text(
                    'Sleep goal not configured',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Self-reported sleep interval and wellness target; not a medical measurement.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          // Actions Row
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              AppButton(
                label: 'Add Sleep Record',
                icon: Icons.bedtime_outlined,
                onPressed: () => _openEditor(context, vm),
              ),
              OutlinedButton.icon(
                onPressed: () => _openGoalDialog(context, vm),
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Sleep Goal'),
              ),
              OutlinedButton.icon(
                onPressed: () => _openHistory(context, vm),
                icon: const Icon(Icons.history),
                label: const Text('Sleep History'),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space16),
          // Weekly / Monthly Trend Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sleep Trend',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('7D'),
                      selected: _chartDays == 7,
                      onSelected: (_) => setState(() => _chartDays = 7),
                    ),
                    const SizedBox(width: AppDimensions.space4),
                    ChoiceChip(
                      label: const Text('30D'),
                      selected: _chartDays == 30,
                      onSelected: (_) => setState(() => _chartDays = 30),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  analytics.averageDailyMinutes == null
                      ? 'Average: N/A (0 recorded days)'
                      : 'Average: ${SleepCalculator.formatDuration(analytics.averageDailyMinutes!.round())} across ${analytics.recordedDayCount} recorded days',
                  style: theme.textTheme.bodySmall,
                ),
                if (analytics.longestMinutes != null &&
                    analytics.shortestMinutes != null) ...[
                  const SizedBox(height: AppDimensions.space4),
                  Text(
                    'Longest: ${SleepCalculator.formatDuration(analytics.longestMinutes!)}  ·  Shortest: ${SleepCalculator.formatDuration(analytics.shortestMinutes!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppDimensions.space12),
                SleepDurationChart(
                  dailySeries: vm.chartSeries(_chartDays),
                  targetMinutes: vm.dailyTargetMinutes,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space16),
          Text('Recent Sleep Records', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppDimensions.space8),
          if (recent.isEmpty)
            const EmptyStateWidget(
              icon: Icons.bedtime_outlined,
              title: 'No sleep records yet',
              description:
                  'Tap Add Sleep Record to log your bedtime and wake-up time.',
            )
          else
            for (final record in recent) ...[
              AppCard(
                onTap: () => _openDetailsSheet(context, vm, record),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${SleepCalculator.formatDuration(record.sleepDurationMinutes)} · ${record.sleepDate}',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppDimensions.space4),
                          Text(
                            '${_formatTime(record.bedtime)} -> ${_formatTime(record.wakeUpTime)}'
                            '${record.sleepQuality != null ? ' · ${record.sleepQuality}/5 ${SleepCalculator.qualityLabel(record.sleepQuality)}' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (record.hasPendingWrites || record.isFromCache)
                      SyncStatusIndicator(
                        status: record.hasPendingWrites
                            ? SyncStatus.pending
                            : SyncStatus.offline,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.space8),
            ],
        ],
      ),
    );
  }
}

/// Dialog for creating or editing a sleep record with live duration calculation.
class SleepRecordEditorDialog extends StatefulWidget {
  const SleepRecordEditorDialog({
    super.key,
    required this.vm,
    this.existing,
  });

  final SleepViewModel vm;
  final SleepRecord? existing;

  @override
  State<SleepRecordEditorDialog> createState() =>
      _SleepRecordEditorDialogState();
}

class _SleepRecordEditorDialogState extends State<SleepRecordEditorDialog> {
  late DateTime _bedtime;
  late DateTime _wakeUpTime;
  late final TextEditingController _awakeCtrl;
  late final TextEditingController _notesCtrl;
  int? _quality;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _bedtime = existing.bedtime;
      _wakeUpTime = existing.wakeUpTime;
      _awakeCtrl = TextEditingController(
        text: existing.awakeDurationMinutes.toString(),
      );
      _notesCtrl = TextEditingController(text: existing.notes ?? '');
      _quality = existing.sleepQuality;
    } else {
      final now = DateTime.now();
      final wake = DateTime(now.year, now.month, now.day, 6, 30);
      final safeWake = wake.isAfter(now)
          ? now.subtract(const Duration(minutes: 5))
          : wake;
      _wakeUpTime = safeWake;
      _bedtime = safeWake.subtract(const Duration(hours: 8));
      _awakeCtrl = TextEditingController(text: '0');
      _notesCtrl = TextEditingController();
      _quality = 4;
    }
  }

  @override
  void dispose() {
    _awakeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _fmtDateTime(DateTime dt) {
    final l = dt.toLocal();
    final y = l.year.toString().padLeft(4, '0');
    final m = l.month.toString().padLeft(2, '0');
    final d = l.day.toString().padLeft(2, '0');
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  Future<void> _pickDateTime({required bool isBedtime}) async {
    final initial = isBedtime ? _bedtime : _wakeUpTime;
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: now.subtract(const Duration(days: 365 * 2)),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (pickedTime == null || !mounted) return;
    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    setState(() {
      if (isBedtime) {
        _bedtime = combined;
      } else {
        _wakeUpTime = combined;
      }
      _error = null;
    });
  }

  void _shiftHours(bool isBedtime, int deltaHours) {
    setState(() {
      if (isBedtime) {
        _bedtime = _bedtime.add(Duration(hours: deltaHours));
      } else {
        _wakeUpTime = _wakeUpTime.add(Duration(hours: deltaHours));
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    final awake = int.tryParse(_awakeCtrl.text.trim());
    if (awake == null || awake < 0) {
      setState(() => _error = 'Awake duration must be a non-negative integer.');
      return;
    }
    final validation = SleepCalculator.validateSleepInterval(
      bedtime: _bedtime,
      wakeUpTime: _wakeUpTime,
      awakeDurationMinutes: awake,
    );
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    final ok = widget.existing == null
        ? await widget.vm.createSleepRecord(
            bedtime: _bedtime,
            wakeUpTime: _wakeUpTime,
            awakeDurationMinutes: awake,
            sleepQuality: _quality,
            notes: _notesCtrl.text,
          )
        : await widget.vm.updateSleepRecord(
            existing: widget.existing!,
            bedtime: _bedtime,
            wakeUpTime: _wakeUpTime,
            awakeDurationMinutes: awake,
            sleepQuality: _quality,
            notes: _notesCtrl.text,
          );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = widget.vm.errorMessage ?? 'Unable to save record.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final awake = int.tryParse(_awakeCtrl.text.trim()) ?? 0;
    final previewValidation = SleepCalculator.validateSleepInterval(
      bedtime: _bedtime,
      wakeUpTime: _wakeUpTime,
      awakeDurationMinutes: awake,
    );
    final previewMinutes = previewValidation == null
        ? SleepCalculator.calculateSleepDurationMinutes(
            bedtime: _bedtime,
            wakeUpTime: _wakeUpTime,
            awakeDurationMinutes: awake,
          )
        : null;

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add Sleep Record' : 'Edit Sleep Record',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bedtime', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppDimensions.space4),
            OutlinedButton.icon(
              onPressed: () => _pickDateTime(isBedtime: true),
              icon: const Icon(Icons.nights_stay_outlined),
              label: Text(_fmtDateTime(_bedtime)),
            ),
            Wrap(
              spacing: AppDimensions.space4,
              children: [
                ActionChip(
                  label: const Text('Bed -1h'),
                  onPressed: () => _shiftHours(true, -1),
                ),
                ActionChip(
                  label: const Text('Bed +1h'),
                  onPressed: () => _shiftHours(true, 1),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            Text('Wake-up Time', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppDimensions.space4),
            OutlinedButton.icon(
              onPressed: () => _pickDateTime(isBedtime: false),
              icon: const Icon(Icons.wb_sunny_outlined),
              label: Text(_fmtDateTime(_wakeUpTime)),
            ),
            Wrap(
              spacing: AppDimensions.space4,
              children: [
                ActionChip(
                  label: const Text('Wake -1h'),
                  onPressed: () => _shiftHours(false, -1),
                ),
                ActionChip(
                  label: const Text('Wake +1h'),
                  onPressed: () => _shiftHours(false, 1),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            Text(
              previewMinutes != null
                  ? 'Calculated duration: ${SleepCalculator.formatDuration(previewMinutes)} ($previewMinutes min)'
                  : previewValidation!,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: previewMinutes != null
                    ? theme.colorScheme.primary
                    : theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _awakeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Awake minutes',
                hintText: '0',
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: AppDimensions.space12),
            Text('Sleep Quality (optional)', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppDimensions.space4),
            Wrap(
              spacing: AppDimensions.space4,
              runSpacing: AppDimensions.space4,
              children: [
                for (final entry in SleepCalculator.qualityLabels.entries)
                  ChoiceChip(
                    label: Text('${entry.key} ${entry.value}'),
                    selected: _quality == entry.key,
                    onSelected: (selected) => setState(
                      () => _quality = selected ? entry.key : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _notesCtrl,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
              ),
            ),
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

class _SleepGoalDialog extends StatefulWidget {
  const _SleepGoalDialog({required this.vm});

  final SleepViewModel vm;

  @override
  State<_SleepGoalDialog> createState() => _SleepGoalDialogState();
}

class _SleepGoalDialogState extends State<_SleepGoalDialog> {
  late final TextEditingController _minutesCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _minutesCtrl = TextEditingController(
      text: (widget.vm.dailyTargetMinutes ?? 480).toString(),
    );
  }

  @override
  void dispose() {
    _minutesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final val = int.tryParse(_minutesCtrl.text.trim());
    final err = SleepCalculator.validateGoalMinutes(val);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final ok = await widget.vm.saveDailySleepTargetMinutes(val!);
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
    return AlertDialog(
      title: const Text('Daily Sleep Goal'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppDimensions.space4,
            children: [
              for (final preset in const [420, 480, 540])
                ActionChip(
                  label: Text(SleepCalculator.formatDuration(preset)),
                  onPressed: () {
                    _minutesCtrl.text = preset.toString();
                    setState(() => _error = null);
                  },
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          TextField(
            controller: _minutesCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Daily sleep target (minutes)',
              hintText: '480',
            ),
          ),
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

class _GuestSleepCalculatorDialog extends StatefulWidget {
  const _GuestSleepCalculatorDialog();

  @override
  State<_GuestSleepCalculatorDialog> createState() =>
      _GuestSleepCalculatorDialogState();
}

class _GuestSleepCalculatorDialogState
    extends State<_GuestSleepCalculatorDialog> {
  int _hours = 7;
  int _mins = 30;

  @override
  Widget build(BuildContext context) {
    final total = _hours * 60 + _mins;
    return AlertDialog(
      title: const Text('Guest Sleep Calculator'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Temporary local calculation only (not saved): ${SleepCalculator.formatDuration(total)} ($total min)',
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space4,
            children: [
              ActionChip(
                label: const Text('+30m'),
                onPressed: () => setState(() {
                  final next = (total + 30).clamp(30, 1440);
                  _hours = next ~/ 60;
                  _mins = next % 60;
                }),
              ),
              ActionChip(
                label: const Text('-30m'),
                onPressed: () => setState(() {
                  final next = (total - 30).clamp(30, 1440);
                  _hours = next ~/ 60;
                  _mins = next % 60;
                }),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
