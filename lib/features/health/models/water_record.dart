import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';

/// User-owned water intake record stored at
/// `users/{uid}/water_records/{recordId}`.
class WaterRecord {
  const WaterRecord({
    required this.recordId,
    required this.quantityMl,
    required this.recordedAt,
    required this.recordDate,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const int maxQuantityMl = 10000;

  factory WaterRecord.validated({
    required String recordId,
    required int quantityMl,
    required DateTime recordedAt,
    String? recordDate,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanId = ValueValidators.requireNonEmptyText(
      recordId,
      maxLength: 120,
      label: 'Record ID',
    );
    final cleanQty = ValueValidators.requirePositiveInt(
      quantityMl,
      label: 'Water quantity (ml)',
    );
    if (cleanQty > maxQuantityMl) {
      throw const FormatException(
        'Water quantity must be at most 10,000 ml per entry.',
      );
    }
    final dateKey = recordDate ?? FitPulseDateTime.formatLocalDate(recordedAt);
    if (FitPulseDateTime.tryParseLocalDate(dateKey) == null) {
      throw FormatException('Invalid recordDate: $dateKey');
    }
    return WaterRecord(
      recordId: cleanId,
      quantityMl: cleanQty,
      recordedAt: recordedAt,
      recordDate: dateKey,
      notes: ValueValidators.optionalText(
        notes,
        maxLength: 1000,
        label: 'Notes',
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  factory WaterRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final recordedAt =
        (data['recordedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return WaterRecord.validated(
      recordId: (data['recordId'] as String?) ?? doc.id,
      quantityMl: (data['quantityMl'] as num? ?? 0).toInt(),
      recordedAt: recordedAt,
      recordDate:
          (data['recordDate'] as String?) ??
          FitPulseDateTime.formatLocalDate(recordedAt),
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String recordId;
  final int quantityMl;
  final DateTime recordedAt;
  final String recordDate;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  Map<String, Object?> toCreateMap() => {
    'recordId': recordId,
    'quantityMl': quantityMl,
    'recordedAt': Timestamp.fromDate(recordedAt),
    'recordDate': recordDate,
    if (notes != null) 'notes': notes,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'quantityMl': quantityMl,
    'recordedAt': Timestamp.fromDate(recordedAt),
    'recordDate': recordDate,
    'notes': notes,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };
}
