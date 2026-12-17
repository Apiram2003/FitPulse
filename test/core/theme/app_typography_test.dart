import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Material roles use colour-independent Inter styles', () {
    const theme = AppTypography.textTheme;
    expect(AppTypography.medium, FontWeight.w500);
    for (final (style, size, weight) in [
      (theme.displaySmall!, 32, FontWeight.w700),
      (theme.headlineMedium!, 24, FontWeight.w700),
      (theme.headlineSmall!, 20, FontWeight.w600),
      (theme.titleLarge!, 18, FontWeight.w600),
      (theme.bodyLarge!, 16, FontWeight.w400),
      (theme.bodyMedium!, 14, FontWeight.w400),
      (theme.bodySmall!, 12, FontWeight.w400),
    ]) {
      expect(style.fontFamily, 'Inter');
      expect(style.fontSize, size);
      expect(style.fontWeight, weight);
      expect(style.color, isNull);
    }
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets('Welcome uses Inter and usable controls at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const FitPulseApp());
      for (final (label, size) in [
        ('FitPulse', 32),
        ('Explore FitPulse as a guest.', 16),
      ]) {
        final finder = find.text(label);
        final style = tester.widget<Text>(finder).style!;
        expect(style.fontFamily, 'Inter');
        expect(style.fontSize, size);
        expect(
          MediaQuery.textScalerOf(tester.element(finder)).scale(16),
          16 * scale,
        );
      }
      final button = find.widgetWithText(TextButton, 'Continue as Guest');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      final size = tester.getSize(button);
      expect(size.shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
