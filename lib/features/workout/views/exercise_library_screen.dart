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
import '../models/custom_exercise.dart';
import '../models/exercise_item.dart';
import '../repositories/exercise_library_repository.dart';
import '../viewmodels/exercise_library_viewmodel.dart';
import '../viewmodels/workout_viewmodel.dart';

/// Offline-capable Exercise Library browser for both Guest and authenticated users.
class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key, this.repository});

  final ExerciseLibraryRepository? repository;

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  late final ExerciseLibraryViewModel _vm;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _vm = ExerciseLibraryViewModel(
      widget.repository ?? AssetExerciseLibraryRepository(),
    )..load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _vm.dispose();
    super.dispose();
  }

  String _formatLabel(String raw) {
    return raw
        .split('_')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  void _showDetails(BuildContext context, ExerciseItem item) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, controller) => SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.name, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppDimensions.space8),
              Wrap(
                spacing: AppDimensions.space8,
                runSpacing: AppDimensions.space8,
                children: [
                  Chip(label: Text(_formatLabel(item.muscleGroup))),
                  Chip(label: Text(_formatLabel(item.trackingType))),
                  Chip(label: Text(_formatLabel(item.difficulty))),
                  Chip(label: Text(_formatLabel(item.equipment))),
                ],
              ),
              const SizedBox(height: AppDimensions.space16),
              Text(item.description, style: theme.textTheme.bodyLarge),
              const SizedBox(height: AppDimensions.space16),
              Text('General Instructions', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (var i = 0; i < item.instructions.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${i + 1}. ', style: theme.textTheme.titleSmall),
                      Expanded(
                        child: Text(
                          item.instructions[i],
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppDimensions.space12),
              AppButton(
                label: 'Close',
                variant: AppButtonVariant.outlined,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCustomExerciseEditor(
    BuildContext context,
    WorkoutViewModel workoutVm, {
    CustomExercise? existing,
  }) async {
    if (workoutVm.isGuest) {
      final choice = await GuestAccessDialog.show(context);
      if (!context.mounted) return;
      if (choice == GuestChoice.signIn) {
        await Navigator.of(context).pushNamed(AppRoutes.login);
      } else if (choice == GuestChoice.createAccount) {
        await Navigator.of(context).pushNamed(AppRoutes.registration);
      }
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _CustomExerciseDialog(
        workoutVm: workoutVm,
        existing: existing,
        formatLabel: _formatLabel,
      ),
    );
  }

  Future<void> _deleteCustomExercise(
    BuildContext context,
    WorkoutViewModel workoutVm,
    CustomExercise item,
  ) async {
    final confirmed = await ConfirmationDialog(
      title: 'Delete custom exercise?',
      message:
          'Delete "${item.name}"? Existing workout plans and historical sessions keep their snapshots.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!confirmed || !context.mounted) return;
    await workoutVm.deleteCustomExercise(item.exerciseId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workoutVm = context.watch<WorkoutViewModel?>();
    return ChangeNotifierProvider.value(
      value: _vm,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Exercise Library'),
          actions: [
            if (workoutVm != null)
              IconButton(
                tooltip: 'Add Custom Exercise',
                icon: const Icon(Icons.add),
                onPressed: () => _openCustomExerciseEditor(context, workoutVm),
              ),
          ],
        ),
        body: Consumer<ExerciseLibraryViewModel>(
          builder: (context, vm, _) {
            if (vm.isLoading) {
              return const LoadingStateWidget(
                message: 'Loading exercise library',
              );
            }
            if (vm.errorMessage != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  child: ErrorStateWidget(
                    title: 'Unable to load exercises',
                    message: vm.errorMessage!,
                    onRetry: vm.load,
                  ),
                ),
              );
            }
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenPadding,
                    AppDimensions.space12,
                    AppDimensions.screenPadding,
                    AppDimensions.space8,
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: vm.setQuery,
                    decoration: InputDecoration(
                      hintText: 'Search exercises, muscles, equipment',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: vm.query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                vm.setQuery('');
                              },
                            ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.screenPadding,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          right: AppDimensions.space8,
                        ),
                        child: FilterChip(
                          label: const Text('All muscles'),
                          selected: vm.selectedMuscleGroup == null,
                          onSelected: (_) => vm.setMuscleGroup(null),
                        ),
                      ),
                      for (final group in vm.availableMuscleGroups)
                        Padding(
                          padding: const EdgeInsets.only(
                            right: AppDimensions.space8,
                          ),
                          child: FilterChip(
                            label: Text(_formatLabel(group)),
                            selected: vm.selectedMuscleGroup == group,
                            onSelected: (selected) =>
                                vm.setMuscleGroup(selected ? group : null),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Expanded(
                  child: vm.exercises.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(
                              AppDimensions.screenPadding,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const EmptyStateWidget(
                                  icon: Icons.fitness_center_outlined,
                                  title: 'No matching exercises',
                                  description: 'Try a different search term or clear filters.',
                                ),
                                const SizedBox(height: AppDimensions.space12),
                                AppButton(
                                  label: 'Clear Filters',
                                  variant: AppButtonVariant.outlined,
                                  onPressed: () {
                                    _searchController.clear();
                                    vm.clearFilters();
                                  },
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(
                            AppDimensions.screenPadding,
                          ),
                          itemCount:
                              vm.exercises.length +
                              (workoutVm != null &&
                                      !workoutVm.isGuest &&
                                      workoutVm.customExercises.isNotEmpty
                                  ? workoutVm.customExercises.length + 1
                                  : 0),
                          itemBuilder: (context, index) {
                            final customCount =
                                workoutVm != null &&
                                    !workoutVm.isGuest &&
                                    workoutVm.customExercises.isNotEmpty
                                ? workoutVm.customExercises.length + 1
                                : 0;
                            if (customCount > 0 && index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimensions.space8,
                                ),
                                child: Text(
                                  'Custom Exercises',
                                  style: theme.textTheme.titleMedium,
                                ),
                              );
                            }
                            if (customCount > 0 && index < customCount) {
                              final custom =
                                  workoutVm!.customExercises[index - 1];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimensions.space12,
                                ),
                                child: AppCard(
                                  onTap: () => _showDetails(
                                    context,
                                    custom.toExerciseItem(),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              custom.name,
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            const SizedBox(
                                              height: AppDimensions.space4,
                                            ),
                                            Text(
                                              '${_formatLabel(custom.muscleGroup)} · ${_formatLabel(custom.trackingType)} · Custom',
                                              style: theme.textTheme.bodyMedium!
                                                  .copyWith(
                                                    color: theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (custom
                                              .syncMetadata
                                              ?.hasPendingWrites ==
                                          true)
                                        const SyncStatusIndicator(
                                          status: SyncStatus.pending,
                                        ),
                                      IconButton(
                                        tooltip: 'Edit custom exercise',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () =>
                                            _openCustomExerciseEditor(
                                              context,
                                              workoutVm,
                                              existing: custom,
                                            ),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete custom exercise',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _deleteCustomExercise(
                                          context,
                                          workoutVm,
                                          custom,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            final item = vm.exercises[index - customCount];
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppDimensions.space12,
                              ),
                              child: AppCard(
                                onTap: () => _showDetails(context, item),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(
                                      height: AppDimensions.space4,
                                    ),
                                    Text(
                                      '${_formatLabel(item.muscleGroup)} · ${_formatLabel(item.trackingType)} · ${_formatLabel(item.difficulty)}',
                                      style: theme.textTheme.bodyMedium!
                                          .copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CustomExerciseDialog extends StatefulWidget {
  const _CustomExerciseDialog({
    required this.workoutVm,
    required this.existing,
    required this.formatLabel,
  });

  final WorkoutViewModel workoutVm;
  final CustomExercise? existing;
  final String Function(String) formatLabel;

  @override
  State<_CustomExerciseDialog> createState() => _CustomExerciseDialogState();
}

class _CustomExerciseDialogState extends State<_CustomExerciseDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _muscleCtrl;
  late final TextEditingController _equipCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _notesCtrl;
  late String _trackingType;
  late String _difficulty;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _muscleCtrl = TextEditingController(text: e?.muscleGroup ?? 'chest');
    _equipCtrl = TextEditingController(text: e?.equipment ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _trackingType = e?.trackingType ?? 'strength';
    _difficulty = e?.difficulty ?? 'beginner';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _muscleCtrl.dispose();
    _equipCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'New Custom Exercise'
            : 'Edit Custom Exercise',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Exercise name'),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _muscleCtrl,
              decoration: const InputDecoration(labelText: 'Muscle group'),
            ),
            const SizedBox(height: AppDimensions.space8),
            DropdownButtonFormField<String>(
              initialValue: _trackingType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tracking type'),
              items: [
                for (final t in ExerciseItem.allowedTrackingTypes)
                  DropdownMenuItem(
                    value: t,
                    child: Text(widget.formatLabel(t)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _trackingType = v);
              },
            ),
            const SizedBox(height: AppDimensions.space8),
            DropdownButtonFormField<String>(
              initialValue: _difficulty,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Difficulty'),
              items: [
                for (final d in ExerciseItem.allowedDifficulties)
                  DropdownMenuItem(
                    value: d,
                    child: Text(widget.formatLabel(d)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _difficulty = v);
              },
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _equipCtrl,
              decoration: const InputDecoration(
                labelText: 'Equipment (optional)',
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDimensions.space8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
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
          onPressed: () async {
            try {
              await widget.workoutVm.saveCustomExercise(
                existingId: widget.existing?.exerciseId,
                name: _nameCtrl.text,
                muscleGroup: _muscleCtrl.text,
                trackingType: _trackingType,
                equipment: _equipCtrl.text,
                difficulty: _difficulty,
                description: _descCtrl.text,
                notes: _notesCtrl.text,
              );
              if (context.mounted) Navigator.of(context).pop();
            } catch (e) {
              setState(
                () => _error = widget.workoutVm.errorMessage ?? e.toString(),
              );
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
