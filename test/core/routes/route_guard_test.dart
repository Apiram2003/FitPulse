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
}
