import 'package:fitpulse/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';

void main() {
  for (final state in AccessState.values) {
    test('Access matrix for $state', () {
      expect(RouteGuard.allows(AppRoutes.appearance, state), isTrue);
      expect(
        RouteGuard.allows(AppRoutes.main, state),
        state == AccessState.guest || state == AccessState.eligible,
      );
      expect(
        RouteGuard.allows(AppRoutes.verifyEmail, state),
        state == AccessState.verificationRequired,
      );
      expect(
        RouteGuard.allows(AppRoutes.profileSetup, state),
        state == AccessState.profileIncomplete,
      );
      for (final path in AppRoutes.personal.keys) {
        expect(RouteGuard.allows(path, state), state == AccessState.eligible);
      }
      expect(RouteGuard.allows('/unknown', state), isFalse);
    });
  }
  for (final (name, args, message) in [
    ('/debug', null, 'Page unavailable'),
    ('/unrecognised', null, 'Page unavailable'),
    (AppRoutes.appearance, 42, 'Page unavailable'),
    (AppRoutes.main, null, 'Access restricted'),
    ('/profile', null, 'Access restricted'),
    (AppRoutes.login, null, 'Welcome back'),
    (AppRoutes.registration, null, 'Full name'),
    (AppRoutes.verifyEmail, null, 'Access restricted'),
    (AppRoutes.profileSetup, null, 'Access restricted'),
  ]) {
    testWidgets('Visitor route $name with $args', (t) async {
      await t.pumpWidget(const FitPulseApp());
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed(name, arguments: args);
      await t.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      nav.pop();
      await t.pumpAndSettle();
      expect(find.text('FitPulse'), findsOneWidget);
    });
  }

  testWidgets('Guest Mode clears navigation stack and restricts personal Profile access', (t) async {
    await t.pumpWidget(const FitPulseApp());
    await t.tap(find.text('Continue as Guest'));
    await t.pumpAndSettle();

    expect(find.text('Guest'), findsOneWidget);
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);

    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Profile'));
    await t.pumpAndSettle();

    expect(find.text('Account required'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Continue as Guest'), findsOneWidget);

    await t.tap(find.text('Continue as Guest'));
    await t.pumpAndSettle();
    expect(find.text('Account required'), findsNothing);

    await nav.maybePop();
    await t.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);

    await nav.maybePop();
    await t.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Guest'), findsNothing);
  });
}
