import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/core/theme/app_colors.dart';

double contrast(Color a, Color b) {
  final ratio = (a.computeLuminance() + 0.05) / (b.computeLuminance() + 0.05);
  return ratio < 1 ? 1 / ratio : ratio;
}

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? AppTheme.dark : AppTheme.light;
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    test('Material, Inter and dimensions for dark=$dark', () {
      expect(theme.brightness, dark ? Brightness.dark : Brightness.light);
      expect(theme.useMaterial3, isTrue);
      expect(
        theme.scaffoldBackgroundColor,
        dark ? AppColors.darkBackground : AppColors.lightBackground,
      );
      expect(theme.colorScheme.surface, surface);
      expect(theme.textTheme.bodyLarge!.fontFamily, 'Inter');
      expect(
        (theme.cardTheme.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(16),
      );
      for (final style in [
        theme.elevatedButtonTheme.style!,
        theme.filledButtonTheme.style!,
      ]) {
        expect(style.minimumSize!.resolve({})!.height, 48);
        expect(
          (style.shape!.resolve({})! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(12),
        );
        expect(
          contrast(
            style.foregroundColor!.resolve({})!,
            style.backgroundColor!.resolve({})!,
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    });
    test('Field and focus boundaries for dark=$dark', () {
      final input = theme.inputDecorationTheme;
      for (final border in [
        input.enabledBorder!,
        input.focusedBorder!,
        input.errorBorder!,
        input.focusedErrorBorder!,
      ]) {
        expect(
          contrast(border.borderSide.color, surface),
          greaterThanOrEqualTo(3),
        );
      }
      expect(
        input.focusedBorder!.borderSide.width,
        greaterThan(input.enabledBorder!.borderSide.width),
      );
      expect(
        contrast(theme.colorScheme.error, surface),
        greaterThanOrEqualTo(4.5),
      );
    });
  }
}
