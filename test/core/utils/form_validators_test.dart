import 'package:fitpulse/core/utils/form_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Required text, choices and consent', () {
    expect(FormValidators.requiredText('  '), isNotNull);
    expect(FormValidators.requiredText('Demo'), isNull);
    expect(FormValidators.terms(false), isNotNull);
    expect(FormValidators.terms(true), isNull);
    expect(FormValidators.selection(null), isNotNull);
    expect(FormValidators.selection(<String>{}), isNotNull);
    expect(FormValidators.selection({'Tue'}), isNull);
  });
  test('Email permits aliases and rejects incomplete addresses', () {
    for (final email in [
      '',
      'sample',
      'a b@example.test',
      'a@@example.test',
      'a@example',
      'a@.test',
    ]) {
      expect(FormValidators.email(email), isNotNull);
    }
    expect(FormValidators.email(' demo+form@example.test '), isNull);
  });
  test('Passwords retain spaces and sign-in has no registration minimum', () {
    expect(FormValidators.loginPassword(''), isNotNull);
    expect(FormValidators.loginPassword('x'), isNull);
    expect(FormValidators.registrationPassword('1234567'), isNotNull);
    expect(FormValidators.registrationPassword('1234567 '), isNull);
    expect(FormValidators.confirm('1234567', '1234567 '), isNotNull);
    expect(FormValidators.confirm('1234567 ', '1234567 '), isNull);
  });
  test('Eighteenth birthday and leap day use calendar dates', () {
    final today = DateTime(2026, 12, 17);
    expect(FormValidators.birthDate(null, today), isNotNull);
    expect(FormValidators.birthDate(DateTime(2008, 12, 18), today), isNotNull);
    expect(FormValidators.birthDate(DateTime(2008, 12, 17), today), isNull);
    expect(FormValidators.birthDate(DateTime(2008, 12, 16), today), isNull);
    expect(
      FormValidators.age(DateTime(2008, 2, 29), DateTime(2026, 2, 28)),
      17,
    );
    expect(FormValidators.age(DateTime(2008, 2, 29), DateTime(2026, 3, 1)), 18);
  });
  test('Only finite positive measurements pass', () {
    for (final value in [
      '',
      'text',
      '0',
      '-1',
      'NaN',
      'Infinity',
      '-Infinity',
      '1e999',
    ]) {
      expect(FormValidators.positive(value), isNotNull);
    }
    expect(FormValidators.positive('1.25'), isNull);
  });
}
