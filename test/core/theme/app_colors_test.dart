import 'dart:ui';

import 'package:fitpulse/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('Brand colours match the approved palette', () {
    expect(AppColors.emerald, const Color(0xFF10B981));
    expect(AppColors.green, const Color(0xFF059669));
    expect(AppColors.amber, const Color(0xFFF59E0B));
    expect(AppColors.charcoal, const Color(0xFF111827));
    expect(AppColors.offWhite, const Color(0xFFF8FAFC));
  });
  test('Light colours match the approved palette', () {
    expect(AppColors.lightBackground, const Color(0xFFF8FAFC));
    expect(AppColors.lightSurface, const Color(0xFFFFFFFF));
    expect(AppColors.lightPrimaryText, const Color(0xFF111827));
    expect(AppColors.lightSecondaryText, const Color(0xFF475569));
    expect(AppColors.lightButton, const Color(0xFF047857));
    expect(AppColors.lightButtonText, const Color(0xFFFFFFFF));
    expect(AppColors.lightBorder, const Color(0xFFE2E8F0));
  });
  test('Dark colours match the approved palette', () {
    expect(AppColors.darkBackground, const Color(0xFF111827));
    expect(AppColors.darkSurface, const Color(0xFF1F2937));
    expect(AppColors.darkPrimaryText, const Color(0xFFF9FAFB));
    expect(AppColors.darkSecondaryText, const Color(0xFF94A3B8));
    expect(AppColors.darkButton, const Color(0xFF10B981));
    expect(AppColors.darkButtonText, const Color(0xFF111827));
    expect(AppColors.darkBorder, const Color(0xFF374151));
  });
  test('Modules colours match the approved palette', () {
    expect(AppColors.workout, const Color(0xFF10B981));
    expect(AppColors.nutrition, const Color(0xFFF97316));
    expect(AppColors.weightAndBmi, const Color(0xFF8B5CF6));
    expect(AppColors.hydration, const Color(0xFF0EA5E9));
    expect(AppColors.sleep, const Color(0xFF6366F1));
    expect(AppColors.fitnessGoals, const Color(0xFFF59E0B));
    expect(AppColors.analytics, const Color(0xFF14B8A6));
  });
  test('Status colours match the approved palette', () {
    expect(AppColors.success, const Color(0xFF16A34A));
    expect(AppColors.error, const Color(0xFFDC2626));
    expect(AppColors.warning, const Color(0xFFD97706));
    expect(AppColors.information, const Color(0xFF2563EB));
  });
  test('Normal text and button labels meet 4.5 to 1 contrast', () {
    for (final base in [AppColors.lightBackground, AppColors.lightSurface]) {
      expect(
        contrast(AppColors.lightPrimaryText, base),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(AppColors.lightSecondaryText, base),
        greaterThanOrEqualTo(4.5),
      );
      expect(contrast(AppColors.lightButton, base), greaterThanOrEqualTo(3));
    }
    expect(
      contrast(AppColors.lightButtonText, AppColors.lightButton),
      greaterThanOrEqualTo(4.5),
    );
    for (final base in [AppColors.darkBackground, AppColors.darkSurface]) {
      expect(
        contrast(AppColors.darkPrimaryText, base),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(AppColors.darkSecondaryText, base),
        greaterThanOrEqualTo(4.5),
      );
      expect(contrast(AppColors.darkButton, base), greaterThanOrEqualTo(3));
    }
    expect(
      contrast(AppColors.darkButtonText, AppColors.darkButton),
      greaterThanOrEqualTo(4.5),
    );
  });
}
