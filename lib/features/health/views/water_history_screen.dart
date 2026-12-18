import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/water_record.dart';
import '../viewmodels/water_viewmodel.dart';

/// Shared dialog for creating or editing a water intake record.
class WaterRecordEditorDialog extends StatefulWidget {
  const WaterRecordEditorDialog({
    super.key,
    required this.vm,
    this.existing,
    this.initialDate,
  });

  final WaterViewModel vm;
  final WaterRecord? existing;
  final DateTime? initialDate;

  @override
  State<WaterRecordEditorDialog> createState() =>
      _WaterRecordEditorDialogState();
}

class _WaterRecordEditorDialogState extends State<WaterRecordEditorDialog> {
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _notesCtrl;
  late DateTime _recordedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _qtyCtrl = TextEditingController(
      text: e == null ? '' : e.quantityMl.toString(),
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _recordedAt = e?.recordedAt ?? widget.initialDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recordedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        _recordedAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _recordedAt.hour,
          _recordedAt.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt),
    );
    if (picked != null) {
      setState(() {
        _recordedAt = DateTime(
          _recordedAt.year,
          _recordedAt.month,
          _recordedAt.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;
    final dateStr = FitPulseDateTime.formatLocalDate(_recordedAt);
    final timeStr = FitPulseDateTime.formatLocalTime(_recordedAt);
    return AlertDialog(
      title: Text(isEdit ? 'Edit Water Record' : 'Add Custom Water'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity (ml)'),
            ),
            const SizedBox(height: AppDimensions.space8),
            Wrap(
              spacing: AppDimensions.space8,
              runSpacing: AppDimensions.space8,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today),
                  label: Text('Date: $dateStr'),
                ),
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.access_time),
                  label: Text('Time: $timeStr'),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDimensions.space8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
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
          onPressed: () async {
            final parsed = int.tryParse(_qtyCtrl.text.trim());
            if (parsed == null ||
                parsed <= 0 ||
                parsed > WaterRecord.maxQuantityMl) {
              setState(
                () => _error =
                    'Enter a valid whole number between 1 and 10,000 ml.',
              );
              return;
            }
            try {
              await widget.vm.saveWaterRecord(
                existingRecordId: widget.existing?.recordId,
                quantityMl: parsed,
                recordedAt: _recordedAt,
                notes: _notesCtrl.text,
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

/// Chronological water intake history with period filters, daily summaries,
/// record details, editing, and deletion confirmation.
class WaterHistoryScreen extends StatefulWidget {
  const WaterHistoryScreen({super.key});

  @override
  State<WaterHistoryScreen> createState() => _WaterHistoryScreenState();
}

class _WaterHistoryScreenState extends State<WaterHistoryScreen> {
  // 1 = Today, 7 = 7D, 30 = 30D, null = All
  int? _periodDays = 7;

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

  void _showDetails(
    BuildContext context,
    WaterViewModel vm,
    WaterRecord record,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${record.quantityMl} ml',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                'Recorded: ${record.recordDate} ${FitPulseDateTime.formatLocalTime(record.recordedAt)}',
              ),
              if (record.notes != null && record.notes!.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.space8),
                Text('Notes: ${record.notes}'),
              ],
              const SizedBox(height: AppDimensions.space16),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Edit',
                      variant: AppButtonVariant.outlined,
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        showDialog<void>(
                          context: context,
                          builder: (_) => WaterRecordEditorDialog(
                            vm: vm,
                            existing: record,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: AppButton(
                      label: 'Delete',
                      variant: AppButtonVariant.outlined,
                      onPressed: () async {
                        Navigator.of(sheetCtx).pop();
                        await _deleteRecord(context, vm, record);
                      },
                    ),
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
    final vm = context.watch<WaterViewModel>();
    final now = DateTime.now();
    final cutoff = _periodDays == null
        ? null
        : DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: _periodDays! - 1));

    final filtered = vm.records.where((r) {
      if (cutoff == null) return true;
      final d = FitPulseDateTime.tryParseLocalDate(r.recordDate);
      if (d == null) return false;
      return !d.isBefore(cutoff);
    }).toList();

    final groupedTotals = <String, int>{};
    for (final r in filtered) {
      groupedTotals[r.recordDate] =
          (groupedTotals[r.recordDate] ?? 0) + r.quantityMl;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Water History')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              for (final entry in const <(int?, String)>[
                (1, 'Today'),
                (7, 'Last 7 days'),
                (30, 'Last 30 days'),
                (null, 'All'),
              ])
                FilterChip(
                  label: Text(entry.$2),
                  selected: _periodDays == entry.$1,
                  onSelected: (_) => setState(() => _periodDays = entry.$1),
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          if (filtered.isEmpty)
            const EmptyStateWidget(
              icon: Icons.water_drop_outlined,
              title: 'No water records',
              description: 'Water intake logs matching your filter appear here.',
            )
          else ...[
            if (groupedTotals.isNotEmpty) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Daily Totals', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppDimensions.space4),
                    for (final entry in groupedTotals.entries.take(5))
                      Text('${entry.key}: ${entry.value} ml'),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.space12),
            ],
            for (final record in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                child: AppCard(
                  onTap: () => _showDetails(context, vm, record),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${record.quantityMl} ml · ${record.recordDate} ${FitPulseDateTime.formatLocalTime(record.recordedAt)}',
                              style: theme.textTheme.titleSmall,
                            ),
                            if (record.notes != null &&
                                record.notes!.isNotEmpty)
                              Text(
                                record.notes!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      if (record.syncMetadata?.hasPendingWrites == true)
                        const Padding(
                          padding: EdgeInsets.only(right: AppDimensions.space8),
                          child: SyncStatusIndicator(
                            status: SyncStatus.pending,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Delete water record',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteRecord(context, vm, record),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
