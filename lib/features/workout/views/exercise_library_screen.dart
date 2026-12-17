import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../models/exercise_item.dart';
import '../repositories/exercise_library_repository.dart';
import '../viewmodels/exercise_library_viewmodel.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChangeNotifierProvider.value(
      value: _vm,
      child: Scaffold(
        appBar: AppBar(title: const Text('Exercise Library')),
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
                      : ListView.separated(
                          padding: const EdgeInsets.all(
                            AppDimensions.screenPadding,
                          ),
                          itemCount: vm.exercises.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppDimensions.space12),
                          itemBuilder: (context, index) {
                            final item = vm.exercises[index];
                            return AppCard(
                              onTap: () => _showDetails(context, item),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppDimensions.space4),
                                  Text(
                                    '${_formatLabel(item.muscleGroup)} · ${_formatLabel(item.trackingType)} · ${_formatLabel(item.difficulty)}',
                                    style: theme.textTheme.bodyMedium!.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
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
