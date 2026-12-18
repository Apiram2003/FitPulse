import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/value_validators.dart';

/// User-owned favourite food reference stored at
/// `users/{uid}/favourite_foods/{foodSource}_{foodId}`.
class FavouriteFood {
  const FavouriteFood({
    required this.favouriteId,
    required this.foodId,
    required this.foodSource,
    this.createdAt,
    this.syncMetadata,
  });

  factory FavouriteFood.validated({
    required String foodId,
    required String foodSource,
    DateTime? createdAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    if (foodSource != 'bundled' && foodSource != 'custom') {
      throw FormatException('Unsupported foodSource: $foodSource');
    }
    final cleanFoodId = ValueValidators.requireNonEmptyText(
      foodId,
      maxLength: 120,
      label: 'Food ID',
    );
    return FavouriteFood(
      favouriteId: buildId(foodSource: foodSource, foodId: cleanFoodId),
      foodId: cleanFoodId,
      foodSource: foodSource,
      createdAt: createdAt,
      syncMetadata: syncMetadata,
    );
  }

  factory FavouriteFood.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return FavouriteFood.validated(
      foodId: (data['foodId'] as String?) ?? '',
      foodSource: (data['foodSource'] as String?) ?? 'bundled',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  static String buildId({required String foodSource, required String foodId}) =>
      '${foodSource}_$foodId';

  final String favouriteId;
  final String foodId;
  final String foodSource;
  final DateTime? createdAt;
  final DocumentSyncMetadata? syncMetadata;

  Map<String, Object?> toCreateMap() => {
    'foodId': foodId,
    'foodSource': foodSource,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
