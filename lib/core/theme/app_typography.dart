import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const fontFamily = 'Inter';
  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const semiBold = FontWeight.w600;
  static const bold = FontWeight.w700;

  static const displayHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: bold,
    height: 40 / 32,
    letterSpacing: 0,
  );
  static const pageHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: bold,
    height: 32 / 24,
    letterSpacing: 0,
  );
  static const sectionHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: semiBold,
    height: 28 / 20,
    letterSpacing: 0,
  );
  static const cardHeading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: semiBold,
    height: 24 / 18,
    letterSpacing: 0,
  );
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: regular,
    height: 24 / 16,
    letterSpacing: 0,
  );
  static const secondary = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: regular,
    height: 20 / 14,
    letterSpacing: 0,
  );
  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: regular,
    height: 16 / 12,
    letterSpacing: 0,
  );
  static const textTheme = TextTheme(
    displaySmall: displayHeading,
    headlineMedium: pageHeading,
    headlineSmall: sectionHeading,
    titleLarge: cardHeading,
    bodyLarge: body,
    bodyMedium: secondary,
    bodySmall: caption,
  );
}
