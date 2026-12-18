import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/meal_record.dart';
import '../viewmodels/nutrition_viewmodel.dart';
import 'meal_record_editor_screen.dart';

/// Nutrition history with search, category/date filters, daily & weekly
/// summaries, meal detail inspection, editing, and deletion.
class NutritionHistoryScreen extends StatefulWidget {
  const NutritionHistoryScreen({super.key});

  @override
  State<NutritionHistoryScreen> createState() => _NutritionHistoryScreenState();
}

class _NutritionHistoryScreenState extends State<NutritionHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String? _categoryFilter;
  String? _dateFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatLabel(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<void> _pickDate() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_dateFilter ?? '') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _dateFilter = FitPulseDateTime.formatLocalDate(picked));
    }
  }

  Future<void> _deleteMeal(
    BuildContext context,
    NutritionViewModel vm,
    MealRecord meal,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete meal record?',
      message:
          'Delete ${_formatLabel(meal.mealCategory)} on ${meal.mealDate}? Daily and weekly summaries will be recalculated.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await vm.deleteMealRecord(meal.mealId);
  }

  void _showMealDetails(
    BuildContext context,
    NutritionViewModel vm,
    MealRecord meal,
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
                '${_formatLabel(meal.mealCategory)} · ${meal.mealDate}',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppDimensions.space8),
              Text(
                '${meal.totalCalories.toStringAsFixed(1)} kcal · P ${meal.totalProtein.toStringAsFixed(1)}g · C ${meal.totalCarbohydrates.toStringAsFixed(1)}g · F ${meal.totalFat.toStringAsFixed(1)}g',
              ),
              Text('Fibre: ${meal.computedTotals.formatFibre()}'),
              if (meal.notes != null && meal.notes!.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.space8),
                Text('Notes: ${meal.notes}'),
              ],
              const SizedBox(height: AppDimensions.space12),
              Text('Food Items', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space8),
              for (final item in meal.foodItems)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.foodName),
                  subtitle: Text(
                    '${item.quantityGrams.toStringAsFixed(0)} g (${item.foodSource}) · ${item.calories.toStringAsFixed(1)} kcal',
                  ),
                ),
              const SizedBox(height: AppDimensions.space12),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Edit',
                      variant: AppButtonVariant.outlined,
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MealRecordEditorScreen(existing: meal),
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
                        await _deleteMeal(context, vm, meal);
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
    final vm = context.watch<NutritionViewModel>();
    final summaryDate = _dateFilter ?? vm.selectedDate;
    final daySummary = vm.dailySummaryForDate(summaryDate);
    final weekTotals = vm.weeklySummaryEnding(summaryDate);

    final filtered = vm.mealRecords.where((m) {
      if (_categoryFilter != null && m.mealCategory != _categoryFilter) {
        return false;
      }
      if (_dateFilter != null && m.mealDate != _dateFilter) return false;
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final matchFood = m.foodItems.any(
          (i) => i.foodName.toLowerCase().contains(q),
        );
        final matchNotes = (m.notes ?? '').toLowerCase().contains(q);
        return matchFood || matchNotes;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Nutrition History')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily Summary ($summaryDate)',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  daySummary.hasRecordedMeals
                      ? '${daySummary.totals.caloriesKcal.toStringAsFixed(0)} kcal · P ${daySummary.totals.proteinG.toStringAsFixed(1)}g · C ${daySummary.totals.carbohydratesG.toStringAsFixed(1)}g · F ${daySummary.totals.fatG.toStringAsFixed(1)}g'
                      : 'No meals recorded for $summaryDate.',
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  '7-Day Total (ending $summaryDate)',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  weekTotals.itemCount == 0
                      ? 'No meals recorded in this 7-day window.'
                      : '${weekTotals.caloriesKcal.toStringAsFixed(0)} kcal · P ${weekTotals.proteinG.toStringAsFixed(1)}g · C ${weekTotals.carbohydratesG.toStringAsFixed(1)}g · F ${weekTotals.fatG.toStringAsFixed(1)}g',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Search meal foods or notes',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              FilterChip(
                label: const Text('All categories'),
                selected: _categoryFilter == null,
                onSelected: (_) => setState(() => _categoryFilter = null),
              ),
              for (final c in MealRecord.allowedCategories)
                FilterChip(
                  label: Text(_formatLabel(c)),
                  selected: _categoryFilter == c,
                  onSelected: (sel) =>
                      setState(() => _categoryFilter = sel ? c : null),
                ),
              ActionChip(
                label: Text(_dateFilter ?? 'Filter date'),
                onPressed: _pickDate,
              ),
              if (_dateFilter != null)
                ActionChip(
                  label: const Text('Clear date'),
                  onPressed: () => setState(() => _dateFilter = null),
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          if (filtered.isEmpty)
            const EmptyStateWidget(
              icon: Icons.history,
              title: 'No meal records',
              description: 'Recorded meals matching your filters appear here.',
            )
          else
            for (final meal in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                child: AppCard(
                  onTap: () => _showMealDetails(context, vm, meal),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_formatLabel(meal.mealCategory)} · ${meal.mealDate}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              meal.foodItems.map((i) => i.foodName).join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                            Text(
                              '${meal.totalCalories.toStringAsFixed(0)} kcal · Fibre: ${meal.computedTotals.formatFibre()}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (meal.syncMetadata?.hasPendingWrites == true)
                        const Padding(
                          padding: EdgeInsets.only(right: AppDimensions.space8),
                          child: SyncStatusIndicator(status: SyncStatus.pending),
                        ),
                      IconButton(
                        tooltip: 'Delete meal',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteMeal(context, vm, meal),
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
