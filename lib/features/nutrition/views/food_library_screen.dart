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
import '../models/custom_food.dart';
import '../models/food_item.dart';
import '../repositories/food_library_repository.dart';
import '../viewmodels/food_library_viewmodel.dart';
import '../viewmodels/nutrition_viewmodel.dart';

/// Offline-capable Food Library browser with gram-based nutrition calculator.
class FoodLibraryScreen extends StatefulWidget {
  const FoodLibraryScreen({super.key, this.repository});

  final FoodLibraryRepository? repository;

  @override
  State<FoodLibraryScreen> createState() => _FoodLibraryScreenState();
}

class _FoodLibraryScreenState extends State<FoodLibraryScreen> {
  late final FoodLibraryViewModel _vm;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _vm = FoodLibraryViewModel(
      widget.repository ?? AssetFoodLibraryRepository(),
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

  void _showFoodDetails(BuildContext context, FoodItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FoodDetailSheet(item: item, formatLabel: _formatLabel),
    );
  }

  Future<void> _requireAuthThen(
    BuildContext context,
    NutritionViewModel nutritionVm,
    Future<void> Function() action,
  ) async {
    if (nutritionVm.isGuest) {
      final choice = await GuestAccessDialog.show(context);
      if (!context.mounted) return;
      if (choice == GuestChoice.signIn) {
        await Navigator.of(context).pushNamed(AppRoutes.login);
      } else if (choice == GuestChoice.createAccount) {
        await Navigator.of(context).pushNamed(AppRoutes.registration);
      }
      return;
    }
    await action();
  }

  Future<void> _openCustomFoodEditor(
    BuildContext context,
    NutritionViewModel nutritionVm, {
    CustomFood? existing,
  }) async {
    await _requireAuthThen(context, nutritionVm, () async {
      await showDialog<void>(
        context: context,
        builder: (_) => _CustomFoodDialog(
          nutritionVm: nutritionVm,
          existing: existing,
          formatLabel: _formatLabel,
        ),
      );
    });
  }

  Future<void> _deleteCustomFood(
    BuildContext context,
    NutritionViewModel nutritionVm,
    CustomFood item,
  ) async {
    final ok = await ConfirmationDialog(
      title: 'Delete custom food?',
      message:
          'Delete "${item.foodName}"? Historical meal records keep their saved nutrition snapshots.',
      confirmLabel: 'Delete',
      destructive: true,
    ).show(context);
    if (!ok || !context.mounted) return;
    await nutritionVm.deleteCustomFood(item.foodId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nutritionVm = context.watch<NutritionViewModel?>();
    return ChangeNotifierProvider.value(
      value: _vm,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Food Library'),
          actions: [
            if (nutritionVm != null)
              IconButton(
                tooltip: 'Add Custom Food',
                icon: const Icon(Icons.add),
                onPressed: () => _openCustomFoodEditor(context, nutritionVm),
              ),
          ],
        ),
        body: Consumer<FoodLibraryViewModel>(
          builder: (context, vm, _) {
            if (vm.isLoading) {
              return const LoadingStateWidget(message: 'Loading food library');
            }
            if (vm.errorMessage != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  child: ErrorStateWidget(
                    title: 'Unable to load foods',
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
                      hintText: 'Search Sri Lankan & international foods',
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
                          label: const Text('All origins'),
                          selected: vm.selectedOrigin == null,
                          onSelected: (_) => vm.setOrigin(null),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          right: AppDimensions.space8,
                        ),
                        child: FilterChip(
                          label: const Text('Sri Lankan'),
                          selected: vm.selectedOrigin == 'sri_lankan',
                          onSelected: (selected) =>
                              vm.setOrigin(selected ? 'sri_lankan' : null),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          right: AppDimensions.space8,
                        ),
                        child: FilterChip(
                          label: const Text('International'),
                          selected: vm.selectedOrigin == 'international',
                          onSelected: (selected) =>
                              vm.setOrigin(selected ? 'international' : null),
                        ),
                      ),
                      for (final cat in vm.availableCategories)
                        Padding(
                          padding: const EdgeInsets.only(
                            right: AppDimensions.space8,
                          ),
                          child: FilterChip(
                            label: Text(_formatLabel(cat)),
                            selected: vm.selectedCategory == cat,
                            onSelected: (selected) =>
                                vm.setCategory(selected ? cat : null),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                Expanded(
                  child: vm.foods.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(
                              AppDimensions.screenPadding,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const EmptyStateWidget(
                                  icon: Icons.restaurant_outlined,
                                  title: 'No matching foods',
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
                              vm.foods.length +
                              (nutritionVm != null &&
                                      !nutritionVm.isGuest &&
                                      nutritionVm.customFoods.isNotEmpty
                                  ? nutritionVm.customFoods.length + 1
                                  : 0),
                          itemBuilder: (context, index) {
                            final customCount =
                                nutritionVm != null &&
                                    !nutritionVm.isGuest &&
                                    nutritionVm.customFoods.isNotEmpty
                                ? nutritionVm.customFoods.length + 1
                                : 0;
                            if (customCount > 0 && index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimensions.space8,
                                ),
                                child: Text(
                                  'Custom Foods',
                                  style: theme.textTheme.titleMedium,
                                ),
                              );
                            }
                            if (customCount > 0 && index < customCount) {
                              final custom =
                                  nutritionVm!.customFoods[index - 1];
                              final foodItem = custom.toFoodItem();
                              final isFav = nutritionVm.isFavourite(
                                foodSource: 'custom',
                                foodId: custom.foodId,
                              );
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimensions.space12,
                                ),
                                child: AppCard(
                                  onTap: () =>
                                      _showFoodDetails(context, foodItem),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              custom.foodName,
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            const SizedBox(
                                              height: AppDimensions.space4,
                                            ),
                                            Text(
                                              '${custom.caloriesPer100g.toStringAsFixed(0)} kcal / 100 g · ${_formatLabel(custom.origin)} · Custom',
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
                                      IconButton(
                                        tooltip: isFav
                                            ? 'Remove favourite'
                                            : 'Add favourite',
                                        icon: Icon(
                                          isFav
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          color: isFav
                                              ? theme.colorScheme.error
                                              : null,
                                        ),
                                        onPressed: () =>
                                            nutritionVm.toggleFavourite(
                                              foodSource: 'custom',
                                              foodId: custom.foodId,
                                            ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit custom food',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _openCustomFoodEditor(
                                          context,
                                          nutritionVm,
                                          existing: custom,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete custom food',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _deleteCustomFood(
                                          context,
                                          nutritionVm,
                                          custom,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            final item = vm.foods[index - customCount];
                            final isFav =
                                nutritionVm != null &&
                                !nutritionVm.isGuest &&
                                nutritionVm.isFavourite(
                                  foodSource: 'bundled',
                                  foodId: item.foodId,
                                );
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppDimensions.space12,
                              ),
                              child: AppCard(
                                onTap: () => _showFoodDetails(context, item),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.foodName,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(
                                            height: AppDimensions.space4,
                                          ),
                                          Text(
                                            '${item.caloriesPer100g.toStringAsFixed(0)} kcal / 100 g · ${_formatLabel(item.origin)} · ${_formatLabel(item.category)}',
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
                                    if (nutritionVm != null)
                                      IconButton(
                                        tooltip: isFav
                                            ? 'Remove favourite'
                                            : 'Add favourite',
                                        icon: Icon(
                                          isFav
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          color: isFav
                                              ? theme.colorScheme.error
                                              : null,
                                        ),
                                        onPressed: () => _requireAuthThen(
                                          context,
                                          nutritionVm,
                                          () => nutritionVm.toggleFavourite(
                                            foodSource: 'bundled',
                                            foodId: item.foodId,
                                          ),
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

class _FoodDetailSheet extends StatefulWidget {
  const _FoodDetailSheet({required this.item, required this.formatLabel});

  final FoodItem item;
  final String Function(String) formatLabel;

  @override
  State<_FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends State<_FoodDetailSheet> {
  late final TextEditingController _gramsController;
  double _grams = 100;
  String? _gramsError;

  @override
  void initState() {
    super.initState();
    _gramsController = TextEditingController(text: '100');
  }

  @override
  void dispose() {
    _gramsController.dispose();
    super.dispose();
  }

  void _updateGrams(String raw) {
    final parsed = double.tryParse(raw.trim());
    setState(() {
      if (parsed == null || !parsed.isFinite || parsed <= 0) {
        _gramsError = 'Enter a positive quantity in grams.';
      } else {
        _gramsError = null;
        _grams = parsed;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final breakdown = item.calculateForGrams(_grams);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (_, controller) => SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item.foodName, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppDimensions.space8),
            Wrap(
              spacing: AppDimensions.space8,
              runSpacing: AppDimensions.space8,
              children: [
                Chip(label: Text(widget.formatLabel(item.origin))),
                Chip(label: Text(widget.formatLabel(item.category))),
                Chip(
                  label: Text(
                    item.isEstimated ? 'Estimated values' : 'Reference values',
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            Text(
              'Source: ${item.nutritionSource}',
              style: theme.textTheme.bodySmall!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            Text('Serving Presets', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppDimensions.space8),
            Wrap(
              spacing: AppDimensions.space8,
              runSpacing: AppDimensions.space8,
              children: [
                for (final serving in item.servingSizes)
                  ActionChip(
                    label: Text(
                      '${serving.label} (${serving.grams.toStringAsFixed(0)} g)',
                    ),
                    onPressed: () {
                      final txt = serving.grams.toStringAsFixed(
                        serving.grams == serving.grams.roundToDouble() ? 0 : 1,
                      );
                      _gramsController.text = txt;
                      _updateGrams(txt);
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.space16),
            TextField(
              controller: _gramsController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: _updateGrams,
              decoration: InputDecoration(
                labelText: 'Quantity (g)',
                suffixText: 'g',
                errorText: _gramsError,
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nutrition for ${_grams.toStringAsFixed(0)} g',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    'Calories: ${breakdown.caloriesKcal.toStringAsFixed(1)} kcal',
                  ),
                  Text('Protein: ${breakdown.proteinG.toStringAsFixed(1)} g'),
                  Text(
                    'Carbohydrates: ${breakdown.carbohydratesG.toStringAsFixed(1)} g',
                  ),
                  Text('Fat: ${breakdown.fatG.toStringAsFixed(1)} g'),
                  Text(
                    breakdown.fibreG == null
                        ? 'Fibre: Unavailable'
                        : 'Fibre: ${breakdown.fibreG!.toStringAsFixed(1)} g',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            AppButton(
              label: 'Close',
              variant: AppButtonVariant.outlined,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomFoodDialog extends StatefulWidget {
  const _CustomFoodDialog({
    required this.nutritionVm,
    required this.formatLabel,
    this.existing,
  });

  final NutritionViewModel nutritionVm;
  final String Function(String) formatLabel;
  final CustomFood? existing;

  @override
  State<_CustomFoodDialog> createState() => _CustomFoodDialogState();
}

class _CustomFoodDialogState extends State<_CustomFoodDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fibreCtrl;
  late final TextEditingController _servingLabelCtrl;
  late final TextEditingController _servingGramsCtrl;
  late final TextEditingController _sourceCtrl;
  late String _category;
  late String _origin;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.foodName ?? '');
    _kcalCtrl = TextEditingController(
      text: e == null ? '' : e.caloriesPer100g.toString(),
    );
    _proteinCtrl = TextEditingController(
      text: e == null ? '' : e.proteinPer100g.toString(),
    );
    _carbsCtrl = TextEditingController(
      text: e == null ? '' : e.carbohydratesPer100g.toString(),
    );
    _fatCtrl = TextEditingController(
      text: e == null ? '' : e.fatPer100g.toString(),
    );
    _fibreCtrl = TextEditingController(
      text: e?.fibrePer100g == null ? '' : e!.fibrePer100g.toString(),
    );
    final firstServing = (e != null && e.servingSizes.isNotEmpty)
        ? e.servingSizes.first
        : null;
    _servingLabelCtrl = TextEditingController(
      text: firstServing?.label ?? '1 serving',
    );
    _servingGramsCtrl = TextEditingController(
      text: firstServing == null ? '100' : firstServing.grams.toString(),
    );
    _sourceCtrl = TextEditingController(
      text: e?.nutritionSource ?? 'User Custom Label',
    );
    _category = (e != null && CustomFood.allowedCategories.contains(e.category))
        ? e.category
        : 'mixed_meals';
    _origin = (e != null && CustomFood.allowedOrigins.contains(e.origin))
        ? e.origin
        : 'custom';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _kcalCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _fibreCtrl.dispose();
    _servingLabelCtrl.dispose();
    _servingGramsCtrl.dispose();
    _sourceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'New Custom Food' : 'Edit Custom Food',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Food name'),
            ),
            const SizedBox(height: AppDimensions.space8),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in CustomFood.allowedCategories)
                  DropdownMenuItem(
                    value: c,
                    child: Text(widget.formatLabel(c)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: AppDimensions.space8),
            DropdownButtonFormField<String>(
              initialValue: _origin,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Origin'),
              items: [
                for (final o in CustomFood.allowedOrigins)
                  DropdownMenuItem(
                    value: o,
                    child: Text(widget.formatLabel(o)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _origin = v);
              },
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _kcalCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Calories per 100 g (kcal)',
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _proteinCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Protein per 100 g'),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _carbsCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Carbohydrates per 100 g',
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _fatCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Fat per 100 g'),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _fibreCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Fibre per 100 g (optional)',
              ),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _servingLabelCtrl,
              decoration: const InputDecoration(labelText: 'Serving label'),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _servingGramsCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Serving grams'),
            ),
            const SizedBox(height: AppDimensions.space8),
            TextField(
              controller: _sourceCtrl,
              decoration: const InputDecoration(labelText: 'Nutrition source'),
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
              final kcal = double.parse(_kcalCtrl.text.trim());
              final protein = double.parse(_proteinCtrl.text.trim());
              final carbs = double.parse(_carbsCtrl.text.trim());
              final fat = double.parse(_fatCtrl.text.trim());
              final rawFibre = _fibreCtrl.text.trim();
              final fibre = rawFibre.isEmpty ? null : double.parse(rawFibre);
              final sGrams = double.parse(_servingGramsCtrl.text.trim());
              final serving = FoodServingSize.fromJson({
                'label': _servingLabelCtrl.text,
                'grams': sGrams,
              });
              await widget.nutritionVm.saveCustomFood(
                existingId: widget.existing?.foodId,
                foodName: _nameCtrl.text,
                category: _category,
                origin: _origin,
                caloriesPer100g: kcal,
                proteinPer100g: protein,
                carbohydratesPer100g: carbs,
                fatPer100g: fat,
                fibrePer100g: fibre,
                servingSizes: [serving],
                nutritionSource: _sourceCtrl.text,
              );
              if (context.mounted) Navigator.of(context).pop();
            } catch (e) {
              setState(
                () => _error = widget.nutritionVm.errorMessage ?? e.toString(),
              );
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
