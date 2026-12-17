abstract final class FormValidators {
  static String? requiredText(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;
  static String? email(String? value) {
    final address = value?.trim() ?? '';
    if (address.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$').hasMatch(address) ||
        address.contains('..')) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? loginPassword(String? value) =>
      value == null || value.isEmpty ? 'Enter your password.' : null;
  static String? registrationPassword(String? value) {
    final missing = loginPassword(value);
    if (missing != null) return missing;
    final length = value!.runes.length;
    if (length < 8) return 'Use at least 8 characters.';
    if (length > 4096) return 'Use at most 4096 characters.';
    return null;
  }
  static String? confirm(String? value, String password) =>
      value == null || value.isEmpty
      ? 'Confirm your password.'
      : value != password
      ? 'Passwords do not match.'
      : null;
  static String? terms(bool? accepted) => accepted == true
      ? null
      : 'Accept the terms and privacy policy to continue.';
  static String? selection(Object? value) =>
      value == null || (value is Iterable && value.isEmpty)
      ? 'Choose an option.'
      : null;
  static int age(DateTime birth, DateTime today) {
    final before =
        today.month < birth.month ||
        (today.month == birth.month && today.day < birth.day);
    return today.year - birth.year - (before ? 1 : 0);
  }

  static String? birthDate(DateTime? birth, DateTime today) => birth == null
      ? 'Choose your date of birth.'
      : age(birth, today) < 18
      ? 'You must be at least 18 years old.'
      : null;
  static String? positive(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    return number != null && number.isFinite && number > 0
        ? null
        : 'Enter a number greater than zero.';
  }
}
