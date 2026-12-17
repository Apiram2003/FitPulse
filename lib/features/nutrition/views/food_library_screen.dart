import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../models/food_item.dart';
import '../repositories/food_library_repository.dart';
import '../viewmodels/food_library_viewmodel.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChangeNotifierProvider.value(
      value: _vm,
      child: Scaffold(
        appBar: AppBar(title: const Text('Food Library')),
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
                      : ListView.separated(
                          padding: const EdgeInsets.all(
                            AppDimensions.screenPadding,
                          ),
                          itemCount: vm.foods.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppDimensions.space12),
                          itemBuilder: (context, index) {
                            final item = vm.foods[index];
                            return AppCard(
                              onTap: () => _showFoodDetails(context, item),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.foodName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppDimensions.space4),
                                  Text(
                                    '${item.caloriesPer100g.toStringAsFixed(0)} kcal / 100 g · ${_formatLabel(item.origin)} · ${_formatLabel(item.category)}',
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
