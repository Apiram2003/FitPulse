/// Reusable metric, numeric, and bounded-text validation helpers matching
/// FitPulse Firestore contract constraints.
abstract final class ValueValidators {
  static String requireNonEmptyText(
    String? value, {
    int maxLength = 120,
    String label = 'Value',
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      throw FormatException('$label is required.');
    }
    if (trimmed.length > maxLength) {
      throw FormatException('$label must be at most $maxLength characters.');
    }
    return trimmed;
  }

  static String? optionalText(
    String? value, {
    int maxLength = 1000,
    String label = 'Value',
  }) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxLength) {
      throw FormatException('$label must be at most $maxLength characters.');
    }
    return trimmed;
  }

  static double requirePositiveFinite(num? value, {String label = 'Value'}) {
    if (value == null) {
      throw FormatException('$label is required.');
    }
    final d = value.toDouble();
    if (!d.isFinite || d <= 0) {
      throw FormatException('$label must be a positive finite number.');
    }
    return d;
  }

  static double requireNonNegativeFinite(num? value, {String label = 'Value'}) {
    if (value == null) {
      throw FormatException('$label is required.');
    }
    final d = value.toDouble();
    if (!d.isFinite || d < 0) {
      throw FormatException('$label must be a non-negative finite number.');
    }
    return d;
  }

  static double? optionalNonNegativeFinite(
    num? value, {
    String label = 'Value',
  }) {
    if (value == null) return null;
    return requireNonNegativeFinite(value, label: label);
  }

  static int requirePositiveInt(int? value, {String label = 'Value'}) {
    if (value == null || value <= 0) {
      throw FormatException('$label must be a positive whole number.');
    }
    return value;
  }

  static int requireNonNegativeInt(int? value, {String label = 'Value'}) {
    if (value == null || value < 0) {
      throw FormatException('$label must be zero or greater.');
    }
    return value;
  }
}
