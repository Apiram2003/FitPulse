import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/auth/views/email_verification_screen.dart';
import 'package:fitpulse/features/auth/views/profile_setup_screen.dart';
import 'package:fitpulse/features/auth/views/login_screen.dart';
import 'package:fitpulse/features/auth/views/register_screen.dart';
import 'package:fitpulse/features/auth/views/forgot_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tap(WidgetTester t, String label) async {
  final f = find.text(label);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, int index, String value) async {
  final f = find.byType(TextField).at(index);
  await t.ensureVisible(f);
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

void disconnected() {
  expect(
    find.textContaining('Authentication is not connected'),
    findsOneWidget,
  );
  expect(find.byType(NavigationBar), findsNothing);
  expect(find.byType(ProfileSetupScreen), findsNothing);
}

void main() {
  testWidgets('Login validates and cannot create a session', (t) async {
    await t.pumpWidget(const FitPulseApp());
    await tap(t, 'Sign In');
    await tap(t, 'Sign In');
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    await enter(t, 0, 'demo');
    await tap(t, 'Sign In');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await enter(t, 0, 'demo@example.test');
    await enter(t, 1, 'x');
    expect(
      t.widget<TextField>(find.byType(TextField).last).obscureText,
      isTrue,
    );
    await t.tap(find.byTooltip('Show password'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byType(TextField).last).obscureText,
      isFalse,
    );
    await tap(t, 'Sign In');
    disconnected();
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.pushNamed('/main');
    await t.pumpAndSettle();
    expect(find.text('Access restricted'), findsOneWidget);
  });
  testWidgets(
    'Login to registration validates exact match and terms without advancing',
    (t) async {
      await t.pumpWidget(const FitPulseApp());
      await tap(t, 'Sign In');
      await tap(t, 'Create Account');
      await tap(t, 'Register');
      expect(find.text('This field is required.'), findsOneWidget);
      expect(find.textContaining('Accept the terms'), findsOneWidget);
      await enter(t, 0, 'Demo');
      await enter(t, 1, 'demo@example.test');
      await enter(t, 2, 'short');
      await enter(t, 3, 'other');
      await tap(t, 'Register');
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(find.text('Passwords do not match.'), findsOneWidget);
      await enter(t, 2, 'example8');
      await enter(t, 3, 'example8');
      await tap(t, 'I accept the Terms and Privacy Policy');
      await tap(t, 'Register');
      disconnected();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );
  testWidgets(
    'Recovery validates without claiming delivery and returns to login',
    (t) async {
      await t.pumpWidget(const FitPulseApp());
      await tap(t, 'Sign In');
      await tap(t, 'Forgot Password');
      await enter(t, 0, 'bad');
      await tap(t, 'Send Reset Link');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await enter(t, 0, 'demo@example.test');
      await tap(t, 'Send Reset Link');
      disconnected();
      await tap(t, 'Back to Sign In');
      expect(find.byType(LoginScreen), findsOneWidget);
      await tap(t, 'Continue as Guest');
      expect(find.byType(NavigationBar), findsOneWidget);
      for (final path in ['/verify-email', '/profile-setup']) {
        final nav = t.state<NavigatorState>(find.byType(Navigator));
        nav.pushNamed(path);
        await t.pumpAndSettle();
        expect(find.text('Access restricted'), findsOneWidget);
        nav.pop();
        await t.pumpAndSettle();
      }
    },
  );
  testWidgets(
    'Isolated verification displays supplied address without changing status',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: EmailVerificationScreen(registeredEmail: 'demo@example.test'),
        ),
      );
      expect(find.text('demo@example.test'), findsOneWidget);
      for (final action in [
        'Check Verification',
        'Resend Verification Email',
      ]) {
        await tap(t, action);
        disconnected();
        expect(find.text('Email verified.'), findsNothing);
      }
    },
  );
  testWidgets('Isolated profile validation, date picker and retained input', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: ProfileSetupScreen()));
    await enter(t, 0, '0');
    await enter(t, 1, '-2');
    await tap(t, 'Complete setup');
    expect(find.text('Enter a number greater than zero.'), findsNWidgets(2));
    expect(find.text('Choose your date of birth.'), findsOneWidget);
    expect(find.text('Choose at least one workout day.'), findsOneWidget);
    expect(find.text('Choose an option.'), findsNWidgets(5));
    await tap(t, 'Date of birth');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tap(t, 'Cancel');
    expect(find.text('-2'), findsOneWidget);
    await tap(t, 'Mon');
    await tap(t, 'Preferred workout time');
    expect(find.byType(TimePickerDialog), findsOneWidget);
  });
  for (final dark in [true, false]) {
    testWidgets('Compact 2x forms with keyboard dark=$dark', (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      t.view.viewInsets = const FakeViewPadding(bottom: 200);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final page in [
        LoginScreen(onGuest: () {}),
        const RegisterScreen(),
        const ForgotPasswordScreen(),
        const ProfileSetupScreen(),
        const EmailVerificationScreen(registeredEmail: 'demo@example.test'),
      ]) {
        await t.pumpWidget(
          MaterialApp(theme: dark ? AppTheme.dark : AppTheme.light, home: page),
        );
        await t.pumpAndSettle();
        final form = t.state<FormState>(find.byType(Form));
        form.validate();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
}
