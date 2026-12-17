import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../models/exercise_item.dart';
import '../models/workout_plan.dart';
import '../viewmodels/workout_viewmodel.dart';

class _EditableExerciseRow {
  _EditableExerciseRow({
    required this.exerciseId,
    required this.name,
    required this.trackingType,
    int? sets,
    int? reps,
    double? weightKg,
    int? durationSeconds,
    double? distanceMeters,
    int? restSeconds,
  }) : setsCtrl = TextEditingController(text: (sets ?? 3).toString()),
       repsCtrl = TextEditingController(text: (reps ?? 10).toString()),
       weightCtrl = TextEditingController(
         text: weightKg == null ? '' : weightKg.toString(),
       ),
       durationCtrl = TextEditingController(
         text: (durationSeconds ?? (trackingType == 'cardio' ? 600 : 30))
             .toString(),
       ),
       distanceCtrl = TextEditingController(
         text: distanceMeters == null ? '' : distanceMeters.toString(),
       ),
       restCtrl = TextEditingController(text: (restSeconds ?? 60).toString());

  factory _EditableExerciseRow.fromPlanExercise(WorkoutPlanExercise ex) =>
      _EditableExerciseRow(
        exerciseId: ex.exerciseId,
        name: ex.name,
        trackingType: ex.trackingType,
        sets: ex.targetSets,
        reps: ex.targetReps,
        weightKg: ex.targetWeightKg,
        durationSeconds: ex.targetDurationSeconds,
        distanceMeters: ex.targetDistanceMeters,
        restSeconds: ex.restSeconds,
      );

  factory _EditableExerciseRow.fromExerciseItem(ExerciseItem item) =>
      _EditableExerciseRow(
        exerciseId: item.exerciseId,
        name: item.name,
        trackingType: item.trackingType,
      );

  final String exerciseId;
  final String name;
  final String trackingType;
  final TextEditingController setsCtrl;
  final TextEditingController repsCtrl;
  final TextEditingController weightCtrl;
  final TextEditingController durationCtrl;
  final TextEditingController distanceCtrl;
  final TextEditingController restCtrl;

  WorkoutPlanExercise toPlanExercise() {
    return WorkoutPlanExercise.validated(
      exerciseId: exerciseId,
      name: name,
      trackingType: trackingType,
      targetSets: int.tryParse(setsCtrl.text.trim()),
      targetReps: int.tryParse(repsCtrl.text.trim()),
      targetWeightKg: weightCtrl.text.trim().isEmpty
          ? null
          : double.tryParse(weightCtrl.text.trim()),
      targetDurationSeconds: int.tryParse(durationCtrl.text.trim()),
      targetDistanceMeters: distanceCtrl.text.trim().isEmpty
          ? null
          : double.tryParse(distanceCtrl.text.trim()),
      restSeconds: restCtrl.text.trim().isEmpty
          ? null
          : int.tryParse(restCtrl.text.trim()),
    );
  }

  void dispose() {
    setsCtrl.dispose();
    repsCtrl.dispose();
    weightCtrl.dispose();
    durationCtrl.dispose();
    distanceCtrl.dispose();
    restCtrl.dispose();
  }
}

/// Create or edit a `WorkoutPlan`, supporting exercise selection from bundled
/// and custom exercises, ordering, and tracking-type-specific targets.
class WorkoutPlanEditorScreen extends StatefulWidget {
  const WorkoutPlanEditorScreen({super.key, this.existingPlan});

  final WorkoutPlan? existingPlan;

  @override
  State<WorkoutPlanEditorScreen> createState() =>
      _WorkoutPlanEditorScreenState();
}

class _WorkoutPlanEditorScreenState extends State<WorkoutPlanEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _notesCtrl;
  late String _scheduledDate;
  late String _location;
  late String _difficulty;
  late String _status;
  final List<_EditableExerciseRow> _rows = [];
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPlan;
    _nameCtrl = TextEditingController(text: p?.workoutName ?? '');
    _durationCtrl = TextEditingController(
      text: (p?.estimatedDurationMinutes ?? 35).toString(),
    );
    _notesCtrl = TextEditingController(text: p?.notes ?? '');
    _scheduledDate =
        p?.scheduledDate ?? FitPulseDateTime.formatLocalDate(DateTime.now());
    _location = p?.location ?? 'home';
    _difficulty = p?.difficulty ?? 'beginner';
    _status = p?.status ?? 'scheduled';
    if (p != null) {
      _rows.addAll(p.exercises.map(_EditableExerciseRow.fromPlanExercise));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_scheduledDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _scheduledDate = FitPulseDateTime.formatLocalDate(picked));
    }
  }

  Future<void> _addExercise(WorkoutViewModel vm) async {
    final combined = <ExerciseItem>[
      ...vm.customExercises.map((c) => c.toExerciseItem()),
      ...vm.bundledExercises,
    ];
    var search = '';
    final chosen = await showModalBottomSheet<ExerciseItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final filtered = combined.where((e) {
            if (search.isEmpty) return true;
            return e.name.toLowerCase().contains(search.toLowerCase()) ||
                e.muscleGroup.toLowerCase().contains(search.toLowerCase());
          }).toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            builder: (_, ctrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search bundled & custom exercises',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setModal(() => search = v.trim()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: ctrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      return ListTile(
                        title: Text(item.name),
                        subtitle: Text(
                          '${item.muscleGroup} · ${item.trackingType}',
                        ),
                        onTap: () => Navigator.of(ctx).pop(item),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (chosen != null) {
      setState(() {
        _rows.add(_EditableExerciseRow.fromExerciseItem(chosen));
      });
    }
  }

  void _moveRow(int index, int delta) {
    final next = index + delta;
    if (next < 0 || next >= _rows.length) return;
    setState(() {
      final item = _rows.removeAt(index);
      _rows.insert(next, item);
    });
  }

  Future<void> _save(WorkoutViewModel vm) async {
    setState(() => _submitError = null);
    if (!_formKey.currentState!.validate()) return;
    if (_rows.isEmpty) {
      setState(() => _submitError = 'Add at least one exercise.');
      return;
    }
    try {
      final exercises = _rows.map((r) => r.toPlanExercise()).toList();
      final duration = int.tryParse(_durationCtrl.text.trim()) ?? 0;
      await vm.saveWorkoutPlan(
        existingPlanId: widget.existingPlan?.planId,
        workoutName: _nameCtrl.text,
        scheduledDate: _scheduledDate,
        location: _location,
        difficulty: _difficulty,
        estimatedDurationMinutes: duration,
        exercises: exercises,
        notes: _notesCtrl.text,
        status: _status,
        sourceTemplateId: widget.existingPlan?.sourceTemplateId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _submitError = vm.errorMessage ?? e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<WorkoutViewModel>();
    final isEdit = widget.existingPlan != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Workout Plan' : 'Create Workout Plan'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Workout name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required.' : null,
              ),
              const SizedBox(height: AppDimensions.space12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today),
                label: Text('Scheduled date: $_scheduledDate'),
              ),
              const SizedBox(height: AppDimensions.space12),
              DropdownButtonFormField<String>(
                initialValue: _location,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Location'),
                items: const [
                  DropdownMenuItem(value: 'home', child: Text('Home')),
                  DropdownMenuItem(value: 'gym', child: Text('Gym')),
                  DropdownMenuItem(value: 'outdoors', child: Text('Outdoors')),
                  DropdownMenuItem(
                    value: 'no_preference',
                    child: Text('No preference'),
                  ),
                ],
                onChanged: (v) => setState(() => _location = v ?? 'home'),
              ),
              const SizedBox(height: AppDimensions.space12),
              DropdownButtonFormField<String>(
                initialValue: _difficulty,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Difficulty'),
                items: const [
                  DropdownMenuItem(value: 'beginner', child: Text('Beginner')),
                  DropdownMenuItem(
                    value: 'intermediate',
                    child: Text('Intermediate'),
                  ),
                  DropdownMenuItem(value: 'advanced', child: Text('Advanced')),
                ],
                onChanged: (v) => setState(() => _difficulty = v ?? 'beginner'),
              ),
              const SizedBox(height: AppDimensions.space12),
              TextFormField(
                controller: _durationCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Estimated duration (min)',
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || n <= 0) return 'Enter a positive integer.';
                  return null;
                },
              ),
              if (isEdit) ...[
                const SizedBox(height: AppDimensions.space12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(
                      value: 'scheduled',
                      child: Text('Scheduled'),
                    ),
                    DropdownMenuItem(
                      value: 'completed',
                      child: Text('Completed'),
                    ),
                    DropdownMenuItem(value: 'skipped', child: Text('Skipped')),
                    DropdownMenuItem(
                      value: 'cancelled',
                      child: Text('Cancelled'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'scheduled'),
                ),
              ],
              const SizedBox(height: AppDimensions.space12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
              const SizedBox(height: AppDimensions.sectionGap),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Exercises (${_rows.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: () => _addExercise(vm),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Exercise'),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.space8),
              for (var i = 0; i < _rows.length; i++) ...[
                _buildExerciseRowCard(i, _rows[i]),
                const SizedBox(height: AppDimensions.space12),
              ],
              if (_submitError != null) ...[
                Text(
                  _submitError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                const SizedBox(height: AppDimensions.space12),
              ],
              AppButton(
                label: isEdit ? 'Save Changes' : 'Save Workout Plan',
                loading: vm.isSaving,
                onPressed: vm.isSaving ? null : () => _save(vm),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExerciseRowCard(int index, _EditableExerciseRow row) {
    final isStrengthOrBw =
        row.trackingType == 'strength' || row.trackingType == 'bodyweight';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${index + 1}. ${row.name} (${row.trackingType})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Move up',
                icon: const Icon(Icons.arrow_upward, size: 18),
                onPressed: index == 0 ? null : () => _moveRow(index, -1),
              ),
              IconButton(
                tooltip: 'Move down',
                icon: const Icon(Icons.arrow_downward, size: 18),
                onPressed: index == _rows.length - 1
                    ? null
                    : () => _moveRow(index, 1),
              ),
              IconButton(
                tooltip: 'Remove exercise',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () {
                  setState(() {
                    _rows.removeAt(index).dispose();
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space8),
          if (isStrengthOrBw)
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.setsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sets'),
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Expanded(
                  child: TextFormField(
                    controller: row.repsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps'),
                  ),
                ),
                if (row.trackingType == 'strength') ...[
                  const SizedBox(width: AppDimensions.space8),
                  Expanded(
                    child: TextFormField(
                      controller: row.weightCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                      ),
                    ),
                  ),
                ],
              ],
            )
          else if (row.trackingType == 'time_based')
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.setsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sets'),
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Expanded(
                  child: TextFormField(
                    controller: row.durationCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (s)',
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.durationCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (s)',
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.space8),
                Expanded(
                  child: TextFormField(
                    controller: row.distanceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Distance (m)',
                    ),
                  ),
                ),
              ],
            ),
          if (row.trackingType != 'cardio') ...[
            const SizedBox(height: AppDimensions.space8),
            TextFormField(
              controller: row.restCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Rest (s)'),
            ),
          ],
        ],
      ),
    );
  }
}
