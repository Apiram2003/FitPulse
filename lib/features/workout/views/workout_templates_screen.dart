import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/guest_access_dialog.dart';
import '../models/exercise_item.dart';
import '../viewmodels/workout_viewmodel.dart';

/// Browse bundled workout templates, filter by difficulty/location, and create
/// an editable personal workout plan (authenticated users only).
class WorkoutTemplatesScreen extends StatefulWidget {
  const WorkoutTemplatesScreen({super.key});

  @override
  State<WorkoutTemplatesScreen> createState() => _WorkoutTemplatesScreenState();
}

class _WorkoutTemplatesScreenState extends State<WorkoutTemplatesScreen> {
  String? _difficulty;
  String? _location;

  String _fmt(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<void> _useTemplate(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutTemplate template,
  ) async {
    if (vm.isGuest) {
      final choice = await GuestAccessDialog.show(context);
      if (!context.mounted) return;
      if (choice == GuestChoice.signIn) {
        await Navigator.of(context).pushNamed(AppRoutes.login);
      } else if (choice == GuestChoice.createAccount) {
        await Navigator.of(context).pushNamed(AppRoutes.registration);
      }
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !context.mounted) return;
    try {
      final dateStr = FitPulseDateTime.formatLocalDate(picked);
      await vm.createPlanFromTemplate(template, scheduledDate: dateStr);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created "${template.workoutName}" for $dateStr.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vm.errorMessage ?? 'Unable to create plan from template.',
          ),
        ),
      );
    }
  }

  void _showDetails(
    BuildContext context,
    WorkoutViewModel vm,
    WorkoutTemplate template,
  ) {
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
              Text(template.workoutName, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppDimensions.space8),
              Wrap(
                spacing: AppDimensions.space8,
                runSpacing: AppDimensions.space8,
                children: [
                  Chip(label: Text(_fmt(template.difficulty))),
                  Chip(label: Text(_fmt(template.location))),
                  Chip(label: Text('${template.estimatedDurationMinutes} min')),
                ],
              ),
              const SizedBox(height: AppDimensions.space12),
              Text(template.notes, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppDimensions.space16),
              Text('Exercises', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final ex in template.exercises)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(ex.name, style: theme.textTheme.bodyLarge),
                      ),
                      Text(
                        ex.targetSets != null && ex.targetReps != null
                            ? '${ex.targetSets}×${ex.targetReps}'
                            : ex.targetDurationSeconds != null
                            ? '${ex.targetDurationSeconds}s'
                            : _fmt(ex.trackingType),
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppDimensions.space16),
              AppButton(
                label: 'Create Workout Plan',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _useTemplate(context, vm, template);
                },
              ),
              const SizedBox(height: AppDimensions.space8),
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
    final vm = context.watch<WorkoutViewModel>();
    final filtered = vm.templates.where((t) {
      if (_difficulty != null && t.difficulty != _difficulty) return false;
      if (_location != null && t.location != _location) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Templates')),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenPadding,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppDimensions.space8),
                  child: FilterChip(
                    label: const Text('All levels'),
                    selected: _difficulty == null,
                    onSelected: (_) => setState(() => _difficulty = null),
                  ),
                ),
                for (final d in const ['beginner', 'intermediate'])
                  Padding(
                    padding: const EdgeInsets.only(right: AppDimensions.space8),
                    child: FilterChip(
                      label: Text(_fmt(d)),
                      selected: _difficulty == d,
                      onSelected: (s) =>
                          setState(() => _difficulty = s ? d : null),
                    ),
                  ),
                for (final loc in const ['home', 'gym', 'outdoors'])
                  Padding(
                    padding: const EdgeInsets.only(right: AppDimensions.space8),
                    child: FilterChip(
                      label: Text(_fmt(loc)),
                      selected: _location == loc,
                      onSelected: (s) =>
                          setState(() => _location = s ? loc : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: EmptyStateWidget(
                      icon: Icons.view_list_outlined,
                      title: 'No matching templates',
                      description: 'Try clearing a filter.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppDimensions.screenPadding),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppDimensions.space12),
                    itemBuilder: (context, index) {
                      final tpl = filtered[index];
                      return AppCard(
                        onTap: () => _showDetails(context, vm, tpl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tpl.workoutName,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppDimensions.space4),
                            Text(
                              '${_fmt(tpl.difficulty)} · ${_fmt(tpl.location)} · ${tpl.estimatedDurationMinutes} min · ${tpl.exercises.length} exercises',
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
      ),
    );
  }
}
