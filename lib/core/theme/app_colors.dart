import 'dart:ui';

abstract final class AppColors {
  // Brand
  static const emerald = Color(0xFF10B981);
  static const green = Color(0xFF059669);
  static const amber = Color(0xFFF59E0B);
  static const charcoal = Color(0xFF111827);
  static const offWhite = Color(0xFFF8FAFC);

  // Light
  static const lightBackground = offWhite;
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightPrimaryText = charcoal;
  static const lightSecondaryText = Color(0xFF475569);
  static const lightButton = Color(0xFF047857);
  static const lightButtonText = lightSurface;
  static const lightBorder = Color(0xFFE2E8F0);

  // Dark
  static const darkBackground = charcoal;
  static const darkSurface = Color(0xFF1F2937);
  static const darkPrimaryText = Color(0xFFF9FAFB);
  static const darkSecondaryText = Color(0xFF94A3B8);
  static const darkButton = emerald;
  static const darkButtonText = charcoal;
  static const darkBorder = Color(0xFF374151);

  // Modules
  static const workout = emerald;
  static const nutrition = Color(0xFFF97316);
  static const weightAndBmi = Color(0xFF8B5CF6);
  static const hydration = Color(0xFF0EA5E9);
  static const sleep = Color(0xFF6366F1);
  static const fitnessGoals = amber;
  static const analytics = Color(0xFF14B8A6);

  // Status
  static const success = Color(0xFF16A34A);
  static const error = Color(0xFFDC2626);
  static const warning = Color(0xFFD97706);
  static const information = Color(0xFF2563EB);
}
