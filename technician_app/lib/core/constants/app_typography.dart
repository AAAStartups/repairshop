import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Industrial Studio Typography System:
/// - Display / Headlines: Space Grotesk (architectural proportions, tight tracking)
/// - UI / Body: Inter (neutral readability)
/// - Telemetry / Prices / Step IDs: Space Mono (tabular numerals)
class AppTypography {
  static const String fontFamily = 'Inter';
  static const String displayFontFamily = 'SpaceGrotesk';
  static const String monoFontFamily = 'SpaceMono';

  static TextStyle display({bool dark = false, Color? color}) => TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        height: 1.12,
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
      );

  static TextStyle headline({bool dark = false, Color? color}) => TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.55,
        height: 1.18,
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
      );

  static TextStyle title({bool dark = false, Color? color}) => TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.28,
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextInk),
      );

  static TextStyle subtitle({bool dark = false, Color? color}) => TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.2,
        height: 1.35,
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextInk),
      );

  static TextStyle body({bool dark = false, Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color ?? (dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
      );

  static TextStyle bodyMedium({bool dark = false, Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextInk),
      );

  static TextStyle label({bool dark = false, Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        height: 1.3,
        color: color ?? (dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
      );

  static TextStyle caption({bool dark = false, Color? color}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: color ?? (dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
      );

  static TextStyle mono({
    bool dark = false,
    Color? color,
    double size = 11.5,
    FontWeight weight = FontWeight.w700,
    double letterSpacing = 0.6,
  }) =>
      TextStyle(
        fontFamily: monoFontFamily,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: 1.25,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color ?? (dark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
      );

  static TextStyle price({
    bool dark = false,
    Color? color,
    double size = 18,
  }) =>
      TextStyle(
        fontFamily: monoFontFamily,
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.15,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color ?? (dark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
      );

  static TextStyle button({Color? color, double size = 14.5}) => TextStyle(
        fontFamily: displayFontFamily,
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.2,
        color: color ?? AppColors.white,
      );
}
