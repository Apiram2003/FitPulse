import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/legal/data/legal_documents.dart';
import 'package:fitpulse/features/legal/views/legal_document_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Registration links open Terms and Privacy and navigate back safely', (t) async {
    await t.pumpWidget(const FitPulseApp());
    await t.tap(find.text('Create Account'));
    await t.pumpAndSettle();

    // Checkbox starts unchecked and unaccepted submit shows validation error.
    final checkbox = t.widget<CheckboxListTile>(find.byType(CheckboxListTile));
    expect(checkbox.value, isFalse);

    await t.ensureVisible(find.text('Register'));
    await t.tap(find.text('Register'));
    await t.pumpAndSettle();
    expect(
      find.text('Accept the terms and privacy policy to continue.'),
      findsOneWidget,
    );

    // Open Terms of Service
    await t.ensureVisible(find.text('Terms of Service'));
    await t.tap(find.text('Terms of Service'));
    await t.pumpAndSettle();
    expect(find.text('Version 1.0'), findsOneWidget);
    expect(find.text('1. Application Purpose'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);

    // Open Privacy Policy
    await t.ensureVisible(find.text('Privacy Policy'));
    await t.tap(find.text('Privacy Policy'));
    await t.pumpAndSettle();
    expect(find.text('Version 1.0'), findsOneWidget);
    expect(find.text('5. Guest Mode'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);
  });

  testWidgets('Guest can open Terms of Service and Privacy Policy from More', (t) async {
    await t.pumpWidget(const FitPulseApp());
    await t.tap(find.text('Continue as Guest'));
    await t.pumpAndSettle();
    await t.tap(find.text('More'));
    await t.pumpAndSettle();

    for (final label in ['Terms of Service', 'Privacy Policy']) {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      expect(find.text('Version 1.0'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
    }
    expect(find.text('Exit Guest Mode'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('Legal views render on 320x568 at 2x text (dark=$dark)', (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      for (final doc in [
        LegalDocuments.termsOfService,
        LegalDocuments.privacyPolicy,
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: LegalDocumentScreen(document: doc),
            ),
          ),
        );
        expect(find.text(doc.title), findsOneWidget);
        expect(find.text('Version 1.0'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    });
  }
}
