import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/weight_record.dart';
import '../viewmodels/weight_viewmodel.dart';

/// Shared dialog for creating or editing a weight record.
class WeightRecordEditorDialog extends StatefulWidget {
  const WeightRecordEditorDialog({
    super.key,
    required this.vm,
    this.existing,
  });

  final WeightViewModel vm;
  final WeightRecord? existing;

  @override
  State<WeightRecordEditorDialog> createState() =>
      _WeightRecordEditorDialogState();
}

class _WeightRecordEditorDialogState extends State<WeightRecordEditorDialog> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _notesCtrl;
  late DateTime _recordedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _weightCtrl = TextEditingController(
      text: e == null ? '' : e.weightKg.toStringAsFixed(1),
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _recordedAt = e?.recordedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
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
      title: Text(isEdit ? 'Edit Weight Record' : 'Add Weight'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _weightCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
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
            final parsed = double.tryParse(_weightCtrl.text.trim());
            if (parsed == null ||
                !parsed.isFinite ||
                parsed <= 0 ||
                parsed > WeightRecord.maxWeightKg) {
              setState(
                () => _error = 'Enter a valid weight between 0.1 and 500 kg.',
              );
              return;
            }
            try {
              await widget.vm.saveWeightRecord(
                existingRecordId: widget.existing?.recordId,
                weightKg: parsed,
                recordedAt: _recordedAt,
                heightCmSnapshotOverride: widget.existing?.heightCmSnapshot,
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

/// Chronological latest-first Weight & BMI History with date filtering,
/// record detail inspection, editing, and deletion confirmation.
class WeightHistoryScreen extends StatefulWidget {
  const WeightHistoryScreen({super.key});

  @override
  State<WeightHistoryScreen> createState() => _WeightHistoryScreenState();
}

class _WeightHistoryScreenState extends State<WeightHistoryScreen> {
  String? _dateFilter;
  int? _windowDays;

  Future<void> _pickDateFilter() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_dateFilter ?? '') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        _dateFilter = FitPulseDateTime.formatLocalDate(picked);
        _windowDays = null;
      });
    }
  }

  Future<void> _deleteRecord(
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

  void _showDetails(
    BuildContext context,
    WeightViewModel vm,
    WeightRecord record,
  ) {
    final theme = Theme.of(context);
    final bmi = record.historicalBmi;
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
                '${record.weightKg.toStringAsFixed(1)} kg',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                'Recorded: ${record.recordDate} ${FitPulseDateTime.formatLocalTime(record.recordedAt)}',
              ),
              Text(
                record.heightCmSnapshot != null
                    ? 'Height snapshot: ${record.heightCmSnapshot!.toStringAsFixed(1)} cm'
                    : 'Height snapshot: Unavailable',
              ),
              Text(
                bmi != null
                    ? 'Historical BMI: ${bmi.formattedBmi} (${bmi.classification.label})'
                    : 'Historical BMI: Unavailable (missing height)',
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
                          builder: (_) => WeightRecordEditorDialog(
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
    final vm = context.watch<WeightViewModel>();
    final now = DateTime.now();
    final cutoff = _windowDays == null
        ? null
        : DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: _windowDays! - 1));

    final filtered = vm.allTimeSummary.latestFirst.where((r) {
      if (_dateFilter != null && r.recordDate != _dateFilter) return false;
      if (cutoff != null) {
        final d = DateTime(
          r.recordedAt.year,
          r.recordedAt.month,
          r.recordedAt.day,
        );
        if (d.isBefore(cutoff)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Weight & BMI History')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _windowDays == null && _dateFilter == null,
                onSelected: (_) => setState(() {
                  _windowDays = null;
                  _dateFilter = null;
                }),
              ),
              for (final d in const [7, 30, 90])
                FilterChip(
                  label: Text('${d}D'),
                  selected: _windowDays == d,
                  onSelected: (_) => setState(() {
                    _windowDays = d;
                    _dateFilter = null;
                  }),
                ),
              ActionChip(
                label: Text(_dateFilter ?? 'Pick date'),
                onPressed: _pickDateFilter,
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          if (filtered.isEmpty)
            const EmptyStateWidget(
              icon: Icons.monitor_weight_outlined,
              title: 'No weight records',
              description:
                  'Weight measurements matching your selected filter appear here.',
            )
          else
            for (final record in filtered) ...[
              Builder(
                builder: (context) {
                  final bmi = record.historicalBmi;
                  return Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDimensions.space8,
                    ),
                    child: AppCard(
                      onTap: () => _showDetails(context, vm, record),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record.weightKg.toStringAsFixed(1)} kg · ${record.recordDate} ${FitPulseDateTime.formatLocalTime(record.recordedAt)}',
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: AppDimensions.space4),
                                Text(
                                  bmi != null
                                      ? 'BMI ${bmi.formattedBmi} (${bmi.classification.label}) · Height ${record.heightCmSnapshot!.toStringAsFixed(0)} cm'
                                      : 'Historical BMI: Unavailable',
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (record.notes != null &&
                                    record.notes!.isNotEmpty)
                                  Text(
                                    record.notes!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall!.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (record.syncMetadata?.hasPendingWrites == true)
                            const Padding(
                              padding: EdgeInsets.only(
                                right: AppDimensions.space8,
                              ),
                              child: SyncStatusIndicator(
                                status: SyncStatus.pending,
                              ),
                            ),
                          IconButton(
                            tooltip: 'Delete weight',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteRecord(context, vm, record),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}
