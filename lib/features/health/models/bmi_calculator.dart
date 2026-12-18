import 'weight_record.dart';

/// Standard adult BMI classifications (unrounded BMI boundaries).
enum BmiClassification {
  underweight('Underweight', 'Below 18.5'),
  normalWeight('Normal weight', '18.5 to 24.9'),
  overweight('Overweight', '25.0 to 29.9'),
  obesity('Obesity', '30.0 or above');

  const BmiClassification(this.label, this.rangeLabel);

  final String label;
  final String rangeLabel;
}

/// Calculated BMI result retaining full internal precision.
class BmiResult {
  const BmiResult({
    required this.bmi,
    required this.classification,
    required this.weightKg,
    required this.heightCm,
  });

  final double bmi;
  final BmiClassification classification;
  final double weightKg;
  final double heightCm;

  String get formattedBmi => bmi.toStringAsFixed(2);
}

/// Reusable adult BMI calculation engine.
///
/// BMI is a general adult screening measure, not a medical diagnosis or a
/// complete assessment of individual health.
class BmiCalculator {
  const BmiCalculator._();

  static const String disclaimer =
      'BMI is a general adult screening measure, not a medical diagnosis or a complete assessment of individual health.';

  static BmiResult? calculate({
    required double? weightKg,
    required double? heightCm,
  }) {
    if (weightKg == null ||
        heightCm == null ||
        !weightKg.isFinite ||
        !heightCm.isFinite ||
        weightKg <= 0 ||
        heightCm <= 0) {
      return null;
    }
    final heightM = heightCm / 100.0;
    final bmi = weightKg / (heightM * heightM);
    if (!bmi.isFinite || bmi <= 0) return null;
    return BmiResult(
      bmi: bmi,
      classification: classify(bmi),
      weightKg: weightKg,
      heightCm: heightCm,
    );
  }

  static BmiClassification classify(double unroundedBmi) {
    if (unroundedBmi < 18.5) return BmiClassification.underweight;
    if (unroundedBmi < 25.0) return BmiClassification.normalWeight;
    if (unroundedBmi < 30.0) return BmiClassification.overweight;
    return BmiClassification.obesity;
  }
}

/// Aggregated weight progress summary derived strictly from actual records.
class WeightProgressSummary {
  const WeightProgressSummary({
    required this.chronologicalAsc,
    required this.latestFirst,
    required this.latestRecord,
    required this.previousRecord,
    required this.weightChangeKg,
    required this.targetWeightKg,
  });

  static const WeightProgressSummary empty = WeightProgressSummary(
    chronologicalAsc: [],
    latestFirst: [],
    latestRecord: null,
    previousRecord: null,
    weightChangeKg: null,
    targetWeightKg: null,
  );

  final List<WeightRecord> chronologicalAsc;
  final List<WeightRecord> latestFirst;
  final WeightRecord? latestRecord;
  final WeightRecord? previousRecord;

  /// `latest.weightKg - previous.weightKg` when at least 2 records exist.
  final double? weightChangeKg;

  /// Configured target weight when genuinely available; null otherwise.
  final double? targetWeightKg;
}

/// Reusable weight progress aggregation for M07.4, M07.7, and M07.8.
class WeightProgressCalculator {
  const WeightProgressCalculator._();

  static WeightProgressSummary summarize(
    Iterable<WeightRecord> records, {
    DateTime? now,
    int? daysWindow,
    double? targetWeightKg,
  }) {
    final refNow = now ?? DateTime.now();
    final cutoff = daysWindow == null
        ? null
        : DateTime(
            refNow.year,
            refNow.month,
            refNow.day,
          ).subtract(Duration(days: daysWindow - 1));

    final filtered = records.where((r) {
      if (cutoff == null) return true;
      final d = DateTime(r.recordedAt.year, r.recordedAt.month, r.recordedAt.day);
      return !d.isBefore(cutoff);
    }).toList();

    final asc = List<WeightRecord>.from(filtered)
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    final desc = asc.reversed.toList();

    final latest = desc.isNotEmpty ? desc.first : null;
    final previous = desc.length >= 2 ? desc[1] : null;
    final change = (latest != null && previous != null)
        ? latest.weightKg - previous.weightKg
        : null;

    return WeightProgressSummary(
      chronologicalAsc: List.unmodifiable(asc),
      latestFirst: List.unmodifiable(desc),
      latestRecord: latest,
      previousRecord: previous,
      weightChangeKg: change,
      targetWeightKg: targetWeightKg,
    );
  }
}
