import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/sleep_calculator.dart';
import '../models/sleep_record.dart';
import '../viewmodels/sleep_viewmodel.dart';
import 'sleep_dashboard_screen.dart';

/// Sleep History screen with period filtering, summary, details, edit & delete.
class SleepHistoryScreen extends StatelessWidget {
  const SleepHistoryScreen({super.key});

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _showDetails(
    BuildContext context,
    SleepViewModel vm,
    SleepRecord record,
  ) async {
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
                      await showDialog<void>(
                        context: context,
                        builder: (_) => SleepRecordEditorDialog(
                          vm: vm,
                          existing: record,
                        ),
                      );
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
    final filtered = vm.filteredHistoryRecords;
    final analytics = SleepCalculator.summarizeAnalytics(filtered);

    return Scaffold(
      appBar: AppBar(title: const Text('Sleep History')),
      body: vm.isLoading && vm.records.isEmpty
          ? const LoadingStateWidget(message: 'Loading sleep history')
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              children: [
                Wrap(
                  spacing: AppDimensions.space8,
                  runSpacing: AppDimensions.space8,
                  children: [
                    for (final entry in const [
                      (SleepHistoryPeriod.today, 'Today'),
                      (SleepHistoryPeriod.last7Days, '7D'),
                      (SleepHistoryPeriod.last30Days, '30D'),
                      (SleepHistoryPeriod.all, 'All'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: vm.historyPeriod == entry.$1,
                        onSelected: (_) => vm.setHistoryPeriod(entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: AppDimensions.space12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Period Summary', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppDimensions.space8),
                      Text(
                        '${analytics.recordCount} records · ${analytics.recordedDayCount} recorded days',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        analytics.averageDailyMinutes == null
                            ? 'Average: N/A'
                            : 'Average: ${SleepCalculator.formatDuration(analytics.averageDailyMinutes!.round())}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space12),
                if (filtered.isEmpty)
                  const EmptyStateWidget(
                    icon: Icons.bedtime_outlined,
                    title: 'No sleep records',
                    description:
                        'No sleep records match the selected period.',
                  )
                else
                  for (final record in filtered) ...[
                    AppCard(
                      onTap: () => _showDetails(context, vm, record),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${SleepCalculator.formatDuration(record.sleepDurationMinutes)} · ${record.sleepDate}',
                                  style: theme.textTheme.titleMedium,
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
                          const SizedBox(height: AppDimensions.space4),
                          Text(
                            'Bedtime ${_formatTime(record.bedtime)} -> Wake-up ${_formatTime(record.wakeUpTime)}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppDimensions.space4),
                          Text(
                            record.sleepQuality != null
                                ? 'Quality: ${record.sleepQuality}/5 · ${SleepCalculator.qualityLabel(record.sleepQuality)}'
                                : 'Quality: Not rated',
                            style: theme.textTheme.bodySmall,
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
