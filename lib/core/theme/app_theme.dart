import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_dimensions.dart';
import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static final light = _build(false);
  static final dark = _build(true);

  static ThemeData _build(bool dark) {
    final background = dark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    final text = dark ? AppColors.darkPrimaryText : AppColors.lightPrimaryText;
    final muted = dark
        ? AppColors.darkSecondaryText
        : AppColors.lightSecondaryText;
    final primary = dark ? AppColors.darkButton : AppColors.lightButton;
    final onPrimary = dark
        ? AppColors.darkButtonText
        : AppColors.lightButtonText;
    final divider = dark ? AppColors.darkBorder : AppColors.lightBorder;
    final error = dark ? AppColors.amber : AppColors.error;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.emerald,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      outline: muted,
      outlineVariant: divider,
      error: error,
      onError: dark ? AppColors.charcoal : AppColors.lightSurface,
    );
    const min = Size.square(AppDimensions.minTouchTarget);
    RoundedRectangleBorder rounded(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    final shape = rounded(AppDimensions.buttonRadius);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
      borderSide: BorderSide(color: muted),
    );
    final focus = border.copyWith(
      borderSide: BorderSide(color: primary, width: 2),
    );
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(min),
      shape: WidgetStatePropertyAll(shape),
    );
    final bar = (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
        .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: background,
          systemNavigationBarIconBrightness: dark
              ? Brightness.light
              : Brightness.dark,
        );
    final indicator = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled)
          ? null
          : states.contains(WidgetState.selected)
          ? primary
          : muted,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: AppTypography.fontFamily,
      textTheme: AppTypography.textTheme.apply(
        bodyColor: text,
        displayColor: text,
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarThemeData(
        backgroundColor: surface,
        foregroundColor: text,
        systemOverlayStyle: bar,
        titleTextStyle: AppTypography.pageHeading.copyWith(color: text),
      ),
      cardTheme: CardThemeData(
        color: surface,
        shape: rounded(AppDimensions.cardRadius),
        margin: const EdgeInsets.symmetric(vertical: AppDimensions.cardGap / 2),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          shape: shape,
          minimumSize: min,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          shape: shape,
          minimumSize: min,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused)
                ? BorderSide(color: primary, width: 2)
                : BorderSide(color: muted),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: button),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(minimumSize: WidgetStatePropertyAll(min)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        border: border,
        enabledBorder: border,
        focusedBorder: focus,
        errorBorder: border.copyWith(borderSide: BorderSide(color: error)),
        focusedErrorBorder: focus.copyWith(
          borderSide: BorderSide(color: error, width: 2),
        ),
        hintStyle: AppTypography.body.copyWith(color: muted),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: shape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? onPrimary : muted,
          ),
        ),
        labelTextStyle: WidgetStatePropertyAll(
          AppTypography.caption.copyWith(color: text),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: rounded(AppDimensions.dialogRadius),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDimensions.dialogRadius),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: divider),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? indicator.resolve(s) : null,
        ),
        side: BorderSide(color: muted),
        checkColor: WidgetStatePropertyAll(onPrimary),
      ),
      radioTheme: RadioThemeData(fillColor: indicator),
      switchTheme: SwitchThemeData(
        trackOutlineColor: indicator,
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? primary : surface,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onPrimary : muted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: text,
        contentTextStyle: AppTypography.secondary.copyWith(color: surface),
        actionTextColor: surface,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        shape: rounded(AppDimensions.smallRadius),
        side: BorderSide(color: muted),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
    );
  }
}
