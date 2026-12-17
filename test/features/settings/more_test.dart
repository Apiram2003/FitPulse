import 'package:fitpulse/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final choice in [
    'Continue as Guest',
    'Sign In',
    'Create Account',
    'Back',
  ]) {
    testWidgets('Restricted guest choice $choice', (t) async {
      await t.pumpWidget(const FitPulseApp());
      Future<void> tap(String label) async {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      await tap('Continue as Guest');
      await tap('More');
      await tap('Profile');
      expect(find.text('Account required'), findsOneWidget);
      if (choice == 'Back') {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      } else {
        await tap(choice);
      }
      if (choice == 'Sign In' || choice == 'Create Account') {
        expect(find.text(choice), findsOneWidget);
        expect(
          find.text(choice == 'Sign In' ? 'Welcome back' : 'Full name'),
          findsOneWidget,
        );
        await t.pageBack();
        await t.pumpAndSettle();
      }
      expect(find.text('Profile'), findsOneWidget);
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      expect(nav.canPop(), isFalse);
      nav.pushNamed('/profile');
      await t.pumpAndSettle();
      expect(find.text('Access restricted'), findsOneWidget);
    });
  }
}
