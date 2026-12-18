import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../models/meal_food_item.dart';
import '../viewmodels/nutrition_viewmodel.dart';
import 'meal_record_editor_screen.dart';

/// Displays authenticated user's favourite bundled and custom foods with search,
/// safe handling of deleted custom foods, and quick meal logging.
class FavouriteFoodsScreen extends StatefulWidget {
  const FavouriteFoodsScreen({super.key});

  @override
  State<FavouriteFoodsScreen> createState() => _FavouriteFoodsScreenState();
}

class _FavouriteFoodsScreenState extends State<FavouriteFoodsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<NutritionViewModel>();
    final entries = vm.favourites
        .map((f) => (f, vm.resolveFood(f.foodSource, f.foodId)))
        .where((pair) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          final name = pair.$2.item?.foodName ?? pair.$1.foodId;
          return name.toLowerCase().contains(q);
        })
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Favourite Foods')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Search favourite foods',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: entries.isEmpty
                ? const EmptyStateWidget(
                    icon: Icons.favorite_border,
                    title: 'No favourite foods',
                    description:
                        'Tap the heart icon in Food Library to save favourites.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.screenPadding,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (_, idx) {
                      final (fav, resolved) = entries[idx];
                      final item = resolved.item;
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppDimensions.space8,
                        ),
                        child: AppCard(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item?.foodName ??
                                          'Unavailable custom food (${fav.foodId})',
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: AppDimensions.space4),
                                    Text(
                                      item != null
                                          ? '${item.caloriesPer100g.toStringAsFixed(0)} kcal / 100 g · ${fav.foodSource}'
                                          : 'Original custom food was deleted.',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (item != null)
                                IconButton(
                                  tooltip: 'Log in meal',
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () {
                                    final grams = item.servingSizes.isNotEmpty
                                        ? item.servingSizes.first.grams
                                        : 100.0;
                                    final label = item.servingSizes.isNotEmpty
                                        ? item.servingSizes.first.label
                                        : null;
                                    Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                        builder: (_) => MealRecordEditorScreen(
                                          initialDate: vm.selectedDate,
                                          initialFoodItems: [
                                            MealFoodItem.fromFoodItem(
                                              food: item,
                                              foodSource: fav.foodSource,
                                              quantityGrams: grams,
                                              servingLabel: label,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              IconButton(
                                tooltip: 'Remove favourite',
                                icon: Icon(
                                  Icons.favorite,
                                  color: theme.colorScheme.error,
                                ),
                                onPressed: () => vm.toggleFavourite(
                                  foodSource: fav.foodSource,
                                  foodId: fav.foodId,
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
      ),
    );
  }
}
