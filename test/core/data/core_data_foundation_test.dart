import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitpulse/core/data/firestore_helpers.dart';
import 'package:fitpulse/core/utils/date_time_utils.dart';
import 'package:fitpulse/core/utils/value_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FitPulseDateTime', () {
    test('formats and strictly parses YYYY-MM-DD local dates', () {
      expect(
        FitPulseDateTime.formatLocalDate(DateTime(2026, 2, 9)),
        '2026-02-09',
      );
      expect(
        FitPulseDateTime.tryParseLocalDate('2026-02-28'),
        DateTime(2026, 2, 28),
      );
      expect(FitPulseDateTime.tryParseLocalDate('2026-02-30'), isNull);
      expect(FitPulseDateTime.tryParseLocalDate('2026-13-01'), isNull);
      expect(FitPulseDateTime.tryParseLocalDate('not-a-date'), isNull);
    });

    test('validates HH:mm local time and nearest-minute rounding', () {
      expect(
        FitPulseDateTime.formatLocalTime(DateTime(2026, 1, 1, 7, 5)),
        '07:05',
      );
      expect(FitPulseDateTime.isValidLocalTime('18:00'), isTrue);
      expect(FitPulseDateTime.isValidLocalTime('24:00'), isFalse);

      final start = DateTime(2026, 1, 1, 22, 0, 0);
      expect(
        FitPulseDateTime.nearestMinuteDifference(
          start,
          start.add(const Duration(minutes: 60, seconds: 29)),
        ),
        60,
      );
      expect(
        FitPulseDateTime.nearestMinuteDifference(
          start,
          start.add(const Duration(minutes: 60, seconds: 30)),
        ),
        61,
      );
      expect(
        FitPulseDateTime.nearestMinuteDifference(
          start,
          start.add(const Duration(minutes: 60, seconds: 31)),
        ),
        61,
      );
    });
  });

  group('ValueValidators', () {
    test('validates text bounds and finite numeric constraints', () {
      expect(ValueValidators.requireNonEmptyText('  Squat  '), 'Squat');
      expect(
        () => ValueValidators.requireNonEmptyText('   '),
        throwsFormatException,
      );
      expect(
        () => ValueValidators.requireNonEmptyText('abc', maxLength: 2),
        throwsFormatException,
      );
      expect(ValueValidators.optionalText('   '), isNull);

      expect(ValueValidators.requirePositiveFinite(70.5), 70.5);
      expect(
        () => ValueValidators.requirePositiveFinite(0),
        throwsFormatException,
      );
      expect(
        () => ValueValidators.requirePositiveFinite(double.nan),
        throwsFormatException,
      );
      expect(
        () => ValueValidators.requirePositiveFinite(double.infinity),
        throwsFormatException,
      );
      expect(ValueValidators.requireNonNegativeFinite(0), 0.0);
      expect(ValueValidators.optionalNonNegativeFinite(null), isNull);
    });
  });

  group('FirestoreUserScope, RepositoryErrorMapper & SubscriptionBag', () {
    test('requires non-empty uid and generates unique stable IDs', () {
      expect(
        () => FirestoreUserScope.requireUid('  '),
        throwsA(isA<RepositoryFailure>()),
      );
      expect(FirestoreUserScope.requireUid(' u1 '), 'u1');
      final id1 = FirestoreUserScope.generateStableId('wt');
      final id2 = FirestoreUserScope.generateStableId('wt');
      expect(id1, startsWith('wt_'));
      expect(id1, isNot(equals(id2)));
    });

    test('maps FirebaseException and FormatException safely', () {
      final denied = RepositoryErrorMapper.map(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(denied.code, 'permission-denied');
      expect(denied.message, isNot(contains('users/')));

      final invalid = RepositoryErrorMapper.map(
        const FormatException('Bad field'),
      );
      expect(invalid.code, 'invalid-input');
      expect(invalid.message, 'Bad field');
    });

    test('SubscriptionBag cancels all registered subscriptions', () async {
      final bag = SubscriptionBag();
      var cancelled = false;
      final controller = StreamController<int>(
        onCancel: () => cancelled = true,
      );
      bag.add(controller.stream.listen((_) {}));
      await bag.clear();
      expect(cancelled, isTrue);
    });
  });
}
