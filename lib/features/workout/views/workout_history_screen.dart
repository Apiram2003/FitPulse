import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/workout_session.dart';
import '../viewmodels/workout_viewmodel.dart';

/// Workout history viewer with search, status/date filters, session details,
/// permitted field editing, and deletion with confirmation.
class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _statusFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _fmtStatus(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  String _fmtDuration(int seconds) {
    final mins = seconds ~/ 60;
    final rem = seconds % 60;
    return '${mins}m ${rem.toString().padLeft(2, '0')}s';
  }

  Future<void> _deleteSession(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutSession session,
  ) async {
    final confirmed = await ConfirmationDialog(
      title: 'Delete workout session?',
      message:
          'Delete "${session.workoutName}" from history? This removes it from your workout statistics.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!confirmed || !context.mounted) return;
    await vm.deleteSession(session.sessionId);
  }

  Future<void> _editSessionNotes(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutSession session,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditSessionDialog(
        vm: vm,
        session: session,
        formatStatus: _fmtStatus,
      ),
    );
  }

  void _showDetails(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutSession session,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(session.workoutName, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppDimensions.space8),
              Text(
                '${FitPulseDateTime.formatLocalDate(session.startedAt)} · ${_fmtStatus(session.status)} · ${_fmtDuration(session.durationSeconds)} · ${session.completedExercises}/${session.totalExercises} exercises',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (session.notes != null && session.notes!.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.space12),
                Text(
                  'Notes: ${session.notes}',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppDimensions.space16),
              Text('Exercises', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final ex in session.exerciseRecords)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                  child: Row(
                    children: [
                      Icon(
                        ex.completed
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 18,
                      ),
                      const SizedBox(width: AppDimensions.space8),
                      Expanded(child: Text(ex.name)),
                    ],
                  ),
                ),
              const SizedBox(height: AppDimensions.space16),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Edit',
                      variant: AppButtonVariant.outlined,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _editSessionNotes(context, vm, session);
                      },
                    ),
                  ),
                  const SizedBox(width: AppDimensions.space12),
                  Expanded(
                    child: AppButton(
                      label: 'Delete',
                      variant: AppButtonVariant.outlined,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _deleteSession(context, vm, session);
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
    final vm = context.watch<WorkoutViewModel>();
    final filtered = vm.sessions.where((s) {
      if (_statusFilter != null && s.status != _statusFilter) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final date = FitPulseDateTime.formatLocalDate(s.startedAt);
        return s.workoutName.toLowerCase().contains(q) || date.contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Workout History')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                          Text(
                            'Total Duration',
                            style: theme.textTheme.labelMedium,
                          ),
                          Text(
                            _fmtDuration(vm.totalCompletedDurationSeconds),
                            style: theme.textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space12),
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search by workout name or YYYY-MM-DD',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenPadding,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppDimensions.space8),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: _statusFilter == null,
                    onSelected: (_) => setState(() => _statusFilter = null),
                  ),
                ),
                for (final s in const [
                  'completed',
                  'partially_completed',
                  'skipped',
                  'cancelled',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: AppDimensions.space8),
                    child: FilterChip(
                      label: Text(_fmtStatus(s)),
                      selected: _statusFilter == s,
                      onSelected: (sel) =>
                          setState(() => _statusFilter = sel ? s : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Expanded(
            child: filtered.isEmpty
                ? const SingleChildScrollView(
                    padding: EdgeInsets.all(AppDimensions.screenPadding),
                    child: Center(
                      child: EmptyStateWidget(
                        icon: Icons.history,
                        title: 'No workout sessions',
                        description: 'Recorded workouts will appear here.',
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppDimensions.screenPadding),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppDimensions.space12),
                    itemBuilder: (context, index) {
                      final s = filtered[index];
                      return AppCard(
                        onTap: () => _showDetails(context, vm, s),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.workoutName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppDimensions.space4),
                                  Text(
                                    '${FitPulseDateTime.formatLocalDate(s.startedAt)} · ${_fmtStatus(s.status)} · ${_fmtDuration(s.durationSeconds)}',
                                    style: theme.textTheme.bodyMedium!.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (s.syncMetadata?.hasPendingWrites == true)
                              const SyncStatusIndicator(
                                status: SyncStatus.pending,
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EditSessionDialog extends StatefulWidget {
  const _EditSessionDialog({
    required this.vm,
    required this.session,
    required this.formatStatus,
  });

  final WorkoutViewModel vm;
  final WorkoutSession session;
  final String Function(String) formatStatus;

  @override
  State<_EditSessionDialog> createState() => _EditSessionDialogState();
}

class _EditSessionDialogState extends State<_EditSessionDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _notesCtrl;
  late String _status;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.session.workoutName);
    _notesCtrl = TextEditingController(text: widget.session.notes ?? '');
    _status = widget.session.status;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Session'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Workout name'),
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Status'),
              items: [
                for (final s in const [
                  'completed',
                  'partially_completed',
                  'skipped',
                  'cancelled',
                ])
                  DropdownMenuItem(
                    value: s,
                    child: Text(widget.formatStatus(s)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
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
            await widget.vm.updateHistoricalSession(
              widget.session.copyWith(
                workoutName: _nameCtrl.text,
                status: _status,
                notes: _notesCtrl.text,
              ),
            );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
