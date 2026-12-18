import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../models/food_item.dart';
import '../models/meal_food_item.dart';
import '../models/meal_record.dart';
import '../models/nutrition_calculator.dart';
import '../viewmodels/nutrition_viewmodel.dart';

/// Create or edit a persisted meal record with multi-food selection and live
/// nutrient snapshot calculation.
class MealRecordEditorScreen extends StatefulWidget {
  const MealRecordEditorScreen({
    super.key,
    this.existing,
    this.initialCategory,
    this.initialDate,
    this.initialFoodItems,
  });

  final MealRecord? existing;
  final String? initialCategory;
  final String? initialDate;
  final List<MealFoodItem>? initialFoodItems;

  @override
  State<MealRecordEditorScreen> createState() => _MealRecordEditorScreenState();
}

class _MealRecordEditorScreenState extends State<MealRecordEditorScreen> {
  late String _category;
  late String _mealDate;
  late TimeOfDay _recordedTime;
  late List<MealFoodItem> _items;
  late final TextEditingController _notesController;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _category = e?.mealCategory ?? widget.initialCategory ?? 'breakfast';
    _mealDate =
        e?.mealDate ??
        widget.initialDate ??
        FitPulseDateTime.formatLocalDate(DateTime.now());
    final dt = e?.recordedAt ?? DateTime.now();
    _recordedTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
    _items = List<MealFoodItem>.from(
      e?.foodItems ?? widget.initialFoodItems ?? const [],
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String _formatLabel(String raw) => raw
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  Future<void> _pickDate() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_mealDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _mealDate = FitPulseDateTime.formatLocalDate(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _recordedTime,
    );
    if (picked != null) {
      setState(() => _recordedTime = picked);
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

  Future<void> _editItemQuantity(int index) async {
    final current = _items[index];
    final updated = await showDialog<MealFoodItem>(
      context: context,
      builder: (_) => _EditItemQuantityDialog(item: current),
    );
    if (updated != null) {
      setState(() => _items[index] = updated);
    }
  }

  Future<void> _save(NutritionViewModel vm) async {
    if (_items.isEmpty) {
      setState(() => _error = 'Please add at least one food item.');
      return;
    }
    final date = FitPulseDateTime.tryParseLocalDate(_mealDate) ?? DateTime.now();
    final recordedAt = DateTime(
      date.year,
      date.month,
      date.day,
      _recordedTime.hour,
      _recordedTime.minute,
    );
    try {
      await vm.saveMealRecord(
        existingMealId: widget.existing?.mealId,
        mealCategory: _category,
        mealDate: _mealDate,
        recordedAt: recordedAt,
        foodItems: _items,
        sourceMealPlanId: widget.existing?.sourceMealPlanId,
        notes: _notesController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = vm.errorMessage ?? e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<NutritionViewModel>();
    final totals = NutritionCalculator.sumFoodItems(_items);
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Meal' : 'Add Meal')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Meal category'),
            items: [
              for (final cat in MealRecord.allowedCategories)
                DropdownMenuItem(value: cat, child: Text(_formatLabel(cat))),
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
                label: Text('Date: $_mealDate'),
              ),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.access_time),
                label: Text('Time: ${_recordedTime.format(context)}'),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Food Items (${_items.length})',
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
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppDimensions.space12),
              child: Text('No food items added yet.'),
            )
          else
            for (var i = 0; i < _items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                child: AppCard(
                  onTap: () => _editItemQuantity(i),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _items[i].foodName,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              '${_items[i].quantityGrams.toStringAsFixed(0)} g · ${_items[i].calories.toStringAsFixed(1)} kcal · ${_items[i].foodSource}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit quantity',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _editItemQuantity(i),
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
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Meal Totals', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Calories: ${totals.caloriesKcal.toStringAsFixed(1)} kcal',
                ),
                Text('Protein: ${totals.proteinG.toStringAsFixed(1)} g'),
                Text(
                  'Carbohydrates: ${totals.carbohydratesG.toStringAsFixed(1)} g',
                ),
                Text('Fat: ${totals.fatG.toStringAsFixed(1)} g'),
                Text('Fibre: ${totals.formatFibre()}'),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppDimensions.space12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: AppDimensions.space16),
          AppButton(
            label: isEdit ? 'Save Changes' : 'Save Meal',
            loading: vm.isSaving,
            onPressed: vm.isSaving ? null : () => _save(vm),
          ),
        ],
      ),
    );
  }
}

class FoodPickerSheet extends StatefulWidget {
  const FoodPickerSheet({super.key, required this.vm});

  final NutritionViewModel vm;

  @override
  State<FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends State<FoodPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _favouritesOnly = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectAndConfigure(FoodItem food, String source) async {
    final built = await showDialog<MealFoodItem>(
      context: context,
      builder: (_) => _ConfigureFoodQuantityDialog(food: food, source: source),
    );
    if (built != null && mounted) {
      Navigator.of(context).pop(built);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final candidates = <(FoodItem, String)>[
      for (final c in vm.customFoods) (c.toFoodItem(), 'custom'),
      for (final b in vm.bundledFoods) (b, 'bundled'),
    ].where((pair) {
      final (food, source) = pair;
      if (_favouritesOnly &&
          !vm.isFavourite(foodSource: source, foodId: food.foodId)) {
        return false;
      }
      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return food.foodName.toLowerCase().contains(q) ||
            food.category.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search bundled, custom, or favourite foods',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('All Foods'),
                      selected: !_favouritesOnly,
                      onSelected: (_) =>
                          setState(() => _favouritesOnly = false),
                    ),
                    const SizedBox(width: AppDimensions.space8),
                    FilterChip(
                      label: const Text('Favourites'),
                      selected: _favouritesOnly,
                      onSelected: (_) => setState(() => _favouritesOnly = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: candidates.isEmpty
                ? const Center(child: Text('No matching foods found.'))
                : ListView.builder(
                    controller: controller,
                    itemCount: candidates.length,
                    itemBuilder: (_, idx) {
                      final (food, source) = candidates[idx];
                      return ListTile(
                        title: Text(food.foodName),
                        subtitle: Text(
                          '${food.caloriesPer100g.toStringAsFixed(0)} kcal / 100 g · $source',
                        ),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () => _selectAndConfigure(food, source),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ConfigureFoodQuantityDialog extends StatefulWidget {
  const _ConfigureFoodQuantityDialog({
    required this.food,
    required this.source,
  });

  final FoodItem food;
  final String source;

  @override
  State<_ConfigureFoodQuantityDialog> createState() =>
      _ConfigureFoodQuantityDialogState();
}

class _ConfigureFoodQuantityDialogState
    extends State<_ConfigureFoodQuantityDialog> {
  late final TextEditingController _gramsCtrl;
  String? _selectedLabel;
  String? _error;

  @override
  void initState() {
    super.initState();
    final first = widget.food.servingSizes.isNotEmpty
        ? widget.food.servingSizes.first
        : null;
    _selectedLabel = first?.label;
    _gramsCtrl = TextEditingController(
      text: first == null ? '100' : first.grams.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _gramsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grams = double.tryParse(_gramsCtrl.text.trim());
    final preview = (grams != null && grams.isFinite && grams > 0)
        ? widget.food.calculateForGrams(grams)
        : null;
    return AlertDialog(
      title: Text(widget.food.foodName),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppDimensions.space8,
              runSpacing: AppDimensions.space8,
              children: [
                for (final s in widget.food.servingSizes)
                  ActionChip(
                    label: Text('${s.label} (${s.grams.toStringAsFixed(0)} g)'),
                    onPressed: () {
                      setState(() {
                        _selectedLabel = s.label;
                        _gramsCtrl.text = s.grams.toStringAsFixed(0);
                        _error = null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _gramsCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {
                _selectedLabel = null;
                _error = null;
              }),
              decoration: InputDecoration(
                labelText: 'Quantity (g)',
                errorText: _error,
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: AppDimensions.space8),
              Text(
                '${preview.caloriesKcal.toStringAsFixed(1)} kcal · P ${preview.proteinG.toStringAsFixed(1)}g · C ${preview.carbohydratesG.toStringAsFixed(1)}g · F ${preview.fatG.toStringAsFixed(1)}g',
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
          onPressed: () {
            final parsed = double.tryParse(_gramsCtrl.text.trim());
            if (parsed == null ||
                !parsed.isFinite ||
                parsed <= 0 ||
                parsed > 10000) {
              setState(() => _error = 'Enter a valid quantity (1–10000 g).');
              return;
            }
            Navigator.of(context).pop(
              MealFoodItem.fromFoodItem(
                food: widget.food,
                foodSource: widget.source,
                quantityGrams: parsed,
                servingLabel: _selectedLabel,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _EditItemQuantityDialog extends StatefulWidget {
  const _EditItemQuantityDialog({required this.item});

  final MealFoodItem item;

  @override
  State<_EditItemQuantityDialog> createState() =>
      _EditItemQuantityDialogState();
}

class _EditItemQuantityDialogState extends State<_EditItemQuantityDialog> {
  late final TextEditingController _gramsCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _gramsCtrl = TextEditingController(
      text: widget.item.quantityGrams.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _gramsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item.foodName),
      content: TextField(
        controller: _gramsCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Quantity (g)',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = double.tryParse(_gramsCtrl.text.trim());
            if (parsed == null ||
                !parsed.isFinite ||
                parsed <= 0 ||
                parsed > 10000) {
              setState(() => _error = 'Enter a valid quantity (1–10000 g).');
              return;
            }
            Navigator.of(context).pop(widget.item.withQuantity(parsed));
          },
          child: const Text('Update'),
        ),
      ],
    );
  }
}
