import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/meal_food_item.dart';
import '../models/meal_plan.dart';
import '../models/meal_record.dart';
import '../models/nutrition_calculator.dart';
import '../viewmodels/nutrition_viewmodel.dart';
import 'meal_record_editor_screen.dart';

/// Daily and weekly meal planner with plan CRUD, copy, and atomic consumption.
class MealPlannerScreen extends StatefulWidget {
  const MealPlannerScreen({super.key});

  @override
  State<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends State<MealPlannerScreen> {
  bool _weeklyView = false;

  String _formatLabel(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<void> _openEditor(
    BuildContext context,
    NutritionViewModel vm, {
    MealPlan? existing,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _MealPlanEditorScreen(
          existing: existing,
          initialDate: vm.selectedDate,
        ),
      ),
    );
  }

  Future<void> _copyPlan(
    BuildContext context,
    NutritionViewModel vm,
    MealPlan plan,
  ) async {
    final base =
        FitPulseDateTime.tryParseLocalDate(plan.plannedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: base.add(const Duration(days: 1)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked == null || !context.mounted) return;
    await vm.copyMealPlan(
      plan,
      targetDate: FitPulseDateTime.formatLocalDate(picked),
    );
  }

  Future<void> _deletePlan(
    BuildContext context,
    NutritionViewModel vm,
    MealPlan plan,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete meal plan?',
      message:
          'Delete ${_formatLabel(plan.mealCategory)} plan for ${plan.plannedDate}?',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await vm.deleteMealPlan(plan.mealPlanId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<NutritionViewModel>();
    final baseDate =
        FitPulseDateTime.tryParseLocalDate(vm.selectedDate) ?? DateTime.now();
    final weekEnd = baseDate.add(const Duration(days: 6));
    final plans = _weeklyView
        ? vm.mealPlans.where((p) {
            final d = FitPulseDateTime.tryParseLocalDate(p.plannedDate);
            if (d == null) return false;
            return !d.isBefore(baseDate) && !d.isAfter(weekEnd);
          }).toList()
        : vm.plansForDate(vm.selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal Planner'),
        actions: [
          IconButton(
            tooltip: 'Create Meal Plan',
            icon: const Icon(Icons.add),
            onPressed: () => _openEditor(context, vm),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: const Text('Daily'),
                selected: !_weeklyView,
                onSelected: (_) => setState(() => _weeklyView = false),
              ),
              FilterChip(
                label: const Text('Weekly (7 days)'),
                selected: _weeklyView,
                onSelected: (_) => setState(() => _weeklyView = true),
              ),
              Text(
                vm.selectedDate,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space8),
          Text(
            'Planned meals do not count toward daily nutrition until marked consumed.',
            style: theme.textTheme.bodySmall!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          if (plans.isEmpty)
            const EmptyStateWidget(
              icon: Icons.event_note_outlined,
              title: 'No meal plans',
              description: 'Tap + to create a daily or weekly meal plan.',
            )
          else
            for (final plan in plans)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space12),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_formatLabel(plan.mealCategory)} · ${plan.plannedDate} ${plan.plannedTime}',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Chip(label: Text(_formatLabel(plan.status))),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        '${plan.foodItems.length} item(s) · ~${plan.estimatedCalories.toStringAsFixed(0)} kcal',
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (plan.syncMetadata?.hasPendingWrites == true) ...[
                        const SizedBox(height: AppDimensions.space4),
                        const SyncStatusIndicator(status: SyncStatus.pending),
                      ],
                      const SizedBox(height: AppDimensions.space8),
                      Wrap(
                        spacing: AppDimensions.space8,
                        runSpacing: AppDimensions.space8,
                        children: [
                          if (plan.status == 'planned')
                            AppButton(
                              label: 'Mark Consumed',
                              loading: vm.isSaving,
                              onPressed: vm.isSaving
                                  ? null
                                  : () => vm.consumeMealPlan(plan),
                            ),
                          AppButton(
                            label: 'Edit',
                            variant: AppButtonVariant.outlined,
                            onPressed: () =>
                                _openEditor(context, vm, existing: plan),
                          ),
                          AppButton(
                            label: 'Copy',
                            variant: AppButtonVariant.outlined,
                            onPressed: () => _copyPlan(context, vm, plan),
                          ),
                          IconButton(
                            tooltip: 'Delete plan',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deletePlan(context, vm, plan),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _MealPlanEditorScreen extends StatefulWidget {
  const _MealPlanEditorScreen({this.existing, required this.initialDate});

  final MealPlan? existing;
  final String initialDate;

  @override
  State<_MealPlanEditorScreen> createState() => _MealPlanEditorScreenState();
}

class _MealPlanEditorScreenState extends State<_MealPlanEditorScreen> {
  late String _category;
  late String _plannedDate;
  late String _plannedTime;
  late String _status;
  late List<MealFoodItem> _items;
  late final TextEditingController _notesCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _category = e?.mealCategory ?? 'lunch';
    _plannedDate = e?.plannedDate ?? widget.initialDate;
    _plannedTime = e?.plannedTime ?? '12:30';
    _status = e?.status ?? 'planned';
    _items = List<MealFoodItem>.from(e?.foodItems ?? const []);
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  String _formatLabel(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<void> _pickDate() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_plannedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _plannedDate = FitPulseDateTime.formatLocalDate(picked));
    }
  }

  Future<void> _pickTime() async {
    final parts = _plannedTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 12,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() => _plannedTime = '$hh:$mm');
    }
  }

  Future<void> _addFood(NutritionViewModel vm) async {
    final picked = await showModalBottomSheet<MealFoodItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FoodPickerSheet(vm: vm),
    );
    if (picked != null) {
      setState(() {
        _items.add(picked);
        _error = null;
      });
    }
  }

  Future<void> _save(NutritionViewModel vm) async {
    if (_items.isEmpty) {
      setState(() => _error = 'Please add at least one food item.');
      return;
    }
    try {
      await vm.saveMealPlan(
        existingPlanId: widget.existing?.mealPlanId,
        mealCategory: _category,
        plannedDate: _plannedDate,
        plannedTime: _plannedTime,
        foodItems: _items,
        status: _status,
        consumedMealId: widget.existing?.consumedMealId,
        notes: _notesCtrl.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = vm.errorMessage ?? e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<NutritionViewModel>();
    final totals = NutritionCalculator.sumFoodItems(_items);
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Meal Plan' : 'New Meal Plan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Meal category'),
            items: [
              for (final c in MealRecord.allowedCategories)
                DropdownMenuItem(value: c, child: Text(_formatLabel(c))),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today),
                label: Text('Date: $_plannedDate'),
              ),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.access_time),
                label: Text('Time: $_plannedTime'),
              ),
            ],
          ),
          if (isEdit) ...[
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Status'),
              items: [
                for (final s in MealPlan.allowedStatuses)
                  DropdownMenuItem(value: s, child: Text(_formatLabel(s))),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
          ],
          const SizedBox(height: AppDimensions.space16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Planned Items (${_items.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () => _addFood(vm),
                icon: const Icon(Icons.add),
                label: const Text('Add Food Item'),
              ),
            ],
          ),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.space8),
              child: AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_items[i].foodName),
                          Text(
                            '${_items[i].quantityGrams.toStringAsFixed(0)} g · ${_items[i].calories.toStringAsFixed(1)} kcal',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove item',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => _items.removeAt(i)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppDimensions.space8),
          Text(
            'Estimated Calories: ${totals.caloriesKcal.toStringAsFixed(0)} kcal',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppDimensions.space12),
          TextField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppDimensions.space12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: AppDimensions.space16),
          AppButton(
            label: isEdit ? 'Save Changes' : 'Save Meal Plan',
            loading: vm.isSaving,
            onPressed: vm.isSaving ? null : () => _save(vm),
          ),
        ],
      ),
    );
  }
}
