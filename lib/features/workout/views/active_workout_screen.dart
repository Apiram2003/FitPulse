import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../models/workout_session.dart';
import '../viewmodels/workout_viewmodel.dart';

/// Live workout tracking screen with elapsed timer, rest timer, per-exercise
/// set/cardio/time recording, notes, and completion/skip/cancel actions.
class ActiveWorkoutScreen extends StatefulWidget {
  const ActiveWorkoutScreen({super.key, required this.initialSession});

  final WorkoutSession initialSession;

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late WorkoutSession _session;
  late final TextEditingController _notesCtrl;
  Timer? _elapsedTimer;
  late int _elapsedSeconds;
  String? _error;

  @override
  void initState() {
    super.initState();
    _session = widget.initialSession;
    _notesCtrl = TextEditingController(text: _session.notes ?? '');
    _elapsedSeconds = DateTime.now()
        .difference(_session.startedAt)
        .inSeconds
        .clamp(0, 86400);
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedSeconds = DateTime.now()
              .difference(_session.startedAt)
              .inSeconds
              .clamp(0, 86400);
        });
      }
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _fmtClock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleExerciseCompleted(int exIndex, bool value) {
    final updatedRecords = List<WorkoutExerciseRecord>.from(
      _session.exerciseRecords,
    );
    updatedRecords[exIndex] = updatedRecords[exIndex].copyWith(
      completed: value,
    );
    setState(() {
      _session = _session.copyWith(
        exerciseRecords: updatedRecords,
        completedExercises: updatedRecords.where((e) => e.completed).length,
      );
    });
  }

  void _toggleSetCompleted(int exIndex, int setIndex, bool value) {
    final updatedRecords = List<WorkoutExerciseRecord>.from(
      _session.exerciseRecords,
    );
    final ex = updatedRecords[exIndex];
    final sets = List<WorkoutSetRecord>.from(ex.setRecords);
    sets[setIndex] = sets[setIndex].copyWith(completed: value);
    final allDone = sets.every((s) => s.completed);
    updatedRecords[exIndex] = ex.copyWith(setRecords: sets, completed: allDone);
    setState(() {
      _session = _session.copyWith(
        exerciseRecords: updatedRecords,
        completedExercises: updatedRecords.where((e) => e.completed).length,
      );
    });
    if (value && (ex.restSeconds ?? 0) > 0) {
      context.read<WorkoutViewModel>().startRestTimer(ex.restSeconds!);
    }
  }

  Future<void> _finish(WorkoutViewModel vm, String status) async {
    setState(() => _error = null);
    try {
      await vm.finishSession(
        session: _session,
        status: status,
        durationSeconds: _elapsedSeconds,
        notes: _notesCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = vm.errorMessage ?? e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<WorkoutViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: Text(_session.workoutName),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppDimensions.screenPadding),
            child: Center(
              child: Text(
                _fmtClock(_elapsedSeconds),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          children: [
            if (vm.isRestTimerRunning)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space12),
                child: AppCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Rest Timer: ${_fmtClock(vm.restRemainingSeconds)}',
                        style: theme.textTheme.titleMedium,
                      ),
                      TextButton(
                        onPressed: vm.stopRestTimer,
                        child: const Text('Stop Rest'),
                      ),
                    ],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space12),
                child: OutlinedButton.icon(
                  onPressed: () => vm.startRestTimer(60),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Start 60s Rest Timer'),
                ),
              ),
            for (var i = 0; i < _session.exerciseRecords.length; i++) ...[
              _buildExerciseCard(i, _session.exerciseRecords[i]),
              const SizedBox(height: AppDimensions.space12),
            ],
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Workout notes (optional)',
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: AppDimensions.space12),
            ],
            AppButton(
              label: 'Complete Workout',
              loading: vm.isSaving,
              onPressed: vm.isSaving ? null : () => _finish(vm, 'completed'),
            ),
            const SizedBox(height: AppDimensions.space8),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Partial',
                    variant: AppButtonVariant.outlined,
                    onPressed: vm.isSaving
                        ? null
                        : () => _finish(vm, 'partially_completed'),
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Expanded(
                  child: AppButton(
                    label: 'Skip',
                    variant: AppButtonVariant.text,
                    onPressed: vm.isSaving
                        ? null
                        : () => _finish(vm, 'skipped'),
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Expanded(
                  child: AppButton(
                    label: 'Cancel',
                    variant: AppButtonVariant.text,
                    onPressed: vm.isSaving
                        ? null
                        : () => _finish(vm, 'cancelled'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseCard(int exIndex, WorkoutExerciseRecord ex) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(ex.name),
            subtitle: Text(ex.trackingType),
            value: ex.completed,
            onChanged: (v) => _toggleExerciseCompleted(exIndex, v ?? false),
          ),
          for (var s = 0; s < ex.setRecords.length; s++)
            CheckboxListTile(
              contentPadding: const EdgeInsets.only(left: 12),
              dense: true,
              title: Text(
                'Set ${ex.setRecords[s].setNumber}'
                '${ex.setRecords[s].reps != null ? ' · ${ex.setRecords[s].reps} reps' : ''}'
                '${ex.setRecords[s].weightKg != null ? ' · ${ex.setRecords[s].weightKg} kg' : ''}'
                '${ex.setRecords[s].durationSeconds != null ? ' · ${ex.setRecords[s].durationSeconds} s' : ''}',
              ),
              value: ex.setRecords[s].completed,
              onChanged: (v) => _toggleSetCompleted(exIndex, s, v ?? false),
            ),
          if (ex.trackingType == 'cardio')
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                'Target: ${ex.actualDurationSeconds ?? 0} s'
                '${ex.actualDistanceMeters != null ? ' · ${ex.actualDistanceMeters} m' : ''}',
              ),
            ),
        ],
      ),
    );
  }
}
