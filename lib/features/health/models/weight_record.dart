import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import 'bmi_calculator.dart';

/// User-owned weight measurement stored at
/// `users/{uid}/weight_records/{recordId}`.
class WeightRecord {
  const WeightRecord({
    required this.recordId,
    required this.weightKg,
    required this.heightCmSnapshot,
    required this.recordedAt,
    required this.recordDate,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const double maxWeightKg = 500;
  static const double maxHeightCm = 300;

  factory WeightRecord.validated({
    required String recordId,
    required double weightKg,
    required double? heightCmSnapshot,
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
    final cleanWeight = ValueValidators.requirePositiveFinite(
      weightKg,
      label: 'Weight (kg)',
    );
    if (cleanWeight > maxWeightKg) {
      throw const FormatException('Weight (kg) must be at most 500 kg.');
    }
    double? cleanHeight;
    if (heightCmSnapshot != null) {
      cleanHeight = ValueValidators.requirePositiveFinite(
        heightCmSnapshot,
        label: 'Height (cm)',
      );
      if (cleanHeight > maxHeightCm) {
        throw const FormatException('Height (cm) must be at most 300 cm.');
      }
    }
    final dateKey = recordDate ?? FitPulseDateTime.formatLocalDate(recordedAt);
    if (FitPulseDateTime.tryParseLocalDate(dateKey) == null) {
      throw FormatException('Invalid recordDate: $dateKey');
    }
    return WeightRecord(
      recordId: cleanId,
      weightKg: cleanWeight,
      heightCmSnapshot: cleanHeight,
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

  factory WeightRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawHeight = data['heightCmSnapshot'];
    final recordedAt =
        (data['recordedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return WeightRecord.validated(
      recordId: (data['recordId'] as String?) ?? doc.id,
      weightKg: (data['weightKg'] as num? ?? 0).toDouble(),
      heightCmSnapshot: rawHeight is num && rawHeight > 0
          ? rawHeight.toDouble()
          : null,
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
  final double weightKg;
  final double? heightCmSnapshot;
  final DateTime recordedAt;
  final String recordDate;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  BmiResult? get historicalBmi => BmiCalculator.calculate(
    weightKg: weightKg,
    heightCm: heightCmSnapshot,
  );

  Map<String, Object?> toCreateMap() {
    if (heightCmSnapshot == null || heightCmSnapshot! <= 0) {
      throw const FormatException(
        'A valid profile height (cm) is required before saving weight records.',
      );
    }
    return {
      'recordId': recordId,
      'weightKg': weightKg,
      'heightCmSnapshot': heightCmSnapshot,
      'recordedAt': Timestamp.fromDate(recordedAt),
      'recordDate': recordDate,
      if (notes != null) 'notes': notes,
      ...FirestoreUserScope.auditCreateTimestamps(),
    };
  }

  Map<String, Object?> toUpdateMap() {
    if (heightCmSnapshot == null || heightCmSnapshot! <= 0) {
      throw const FormatException(
        'A valid height snapshot (cm) is required to update weight records.',
      );
    }
    return {
      'weightKg': weightKg,
      'heightCmSnapshot': heightCmSnapshot,
      'recordedAt': Timestamp.fromDate(recordedAt),
      'recordDate': recordDate,
      'notes': notes,
      ...FirestoreUserScope.auditUpdateTimestamp(),
    };
  }
}
