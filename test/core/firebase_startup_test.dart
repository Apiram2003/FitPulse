import 'dart:async';

import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/services/firebase_initialisation_service.dart';
import 'package:fitpulse/features/settings/repositories/theme_preferences_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/theme_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _DarkPreferences extends ThemePreferencesRepository {
  @override
  Future<ThemeMode> load() async => ThemeMode.dark;
}

void main() {
  test(
    'startup suppresses overlapping and subsequent successful starts',
    () async {
      final completion = Completer<void>();
      var calls = 0;
      final sdk = FirebaseInitialisationService(
        initialise: () {
          calls++;
          return completion.future;
        },
      );
      final first = sdk.start();
      await sdk.start();
      expect(sdk.status, FirebaseStatus.initialising);
      completion.complete();
      await first;
      await sdk.start();
      expect(sdk.status, FirebaseStatus.initialised);
      expect(calls, 1);
    },
  );

  testWidgets('failure keeps Guest available and retry preserves navigation', (
    tester,
  ) async {
    var attempts = 0;
    final sdk = FirebaseInitialisationService(
      initialise: () async {
        if (++attempts == 1) throw StateError('private diagnostic');
      },
    );
    await sdk.start();
    expect(sdk.status, FirebaseStatus.failed);
    await tester.pumpWidget(FitPulseApp(firebase: sdk));
    expect(find.textContaining('private diagnostic'), findsNothing);
    await tester.ensureVisible(find.text('Continue as Guest'));
    await tester.tap(find.text('Continue as Guest'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(sdk.status, FirebaseStatus.initialised);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('ready SDK leaves visitors outside protected routes', (
    tester,
  ) async {
    final sdk = FirebaseInitialisationService(initialise: () async {});
    await sdk.start();
    await tester.pumpWidget(FitPulseApp(firebase: sdk));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed(AppRoutes.profileSetup);
    await tester.pumpAndSettle();
    expect(find.text('Access restricted'), findsOneWidget);
  });

  testWidgets('restored dark theme and registration survive pending startup', (
    tester,
  ) async {
    final theme = ThemeViewModel(_DarkPreferences());
    await theme.load();
    final completion = Completer<void>();
    final sdk = FirebaseInitialisationService(
      initialise: () => completion.future,
    )..start();
    await tester.pumpWidget(
      FitPulseApp(firebase: sdk, initializedTheme: theme),
    );
    expect(
      Theme.of(tester.element(find.text('FitPulse'))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsWidgets);
    expect(
      Theme.of(tester.element(find.byType(TextFormField).first)).brightness,
      Brightness.dark,
    );
  });
}
