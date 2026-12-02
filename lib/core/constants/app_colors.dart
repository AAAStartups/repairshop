import 'package:flutter/material.dart';

class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF003A26);
  static const Color primaryLight = Color(0xFF004D33);
  static const Color primaryDark = Color(0xFF002519);
  static const Color accent = Color(0xFFEDB000);
  static const Color accentLight = Color(0xFFF5C842);
  static const Color accentDark = Color(0xFFD4A000);

  // Neutrals
  static const Color darkSurface = Color(0xFF1F2D27);
  static const Color muted = Color(0xFF5F6F67);
  static const Color background = Color(0xFFE8ECEA);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF0A0A0A);

  // Semantic base tokens
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // WCAG AA accessible foreground tokens on light surfaces (>= 4.5:1)
  static const Color successTextLight = Color(0xFF065F46);
  static const Color warningTextLight = Color(0xFF7C5800);
  static const Color errorTextLight = Color(0xFFB91C1C);
  static const Color infoTextLight = Color(0xFF1D4ED8);
  static const Color textSecondaryAccessibleLight = Color(0xFF4F5E57);
  static const Color borderAccessibleLight = Color(0xFF7A8A83);

  // WCAG AA accessible foreground tokens on dark surfaces (>= 4.5:1)
  static const Color successTextDark = Color(0xFF34D399);
  static const Color warningTextDark = Color(0xFFFBBF24);
  static const Color errorTextDark = Color(0xFFF87171);
  static const Color infoTextDark = Color(0xFF60A5FA);
  static const Color primaryTextDark = Color(0xFF6EE7B7);

  // Light Theme Surfaces
  static const Color lightBackground = Color(0xFFE8ECEA);
  static const Color lightSubtle = Color(0xFFF3F6F4);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFD1D9D6);
  static const Color lightTextPrimary = Color(0xFF003A26);
  static const Color lightTextInk = Color(0xFF1F2D27);
  static const Color lightTextSecondary = Color(0xFF4F5E57);
  static const Color lightDivider = Color(0xFFE2EBE7);

  // Dark Theme Surfaces
  static const Color darkBackground = Color(0xFF0A0F0D);
  static const Color darkSubtle = Color(0xFF15201B);
  static const Color darkSurfaceCard = Color(0xFF1F2D27);
  static const Color darkCard = Color(0xFF263330);
  static const Color darkBorder = Color(0xFF384942);
  static const Color darkTextPrimary = Color(0xFFE8ECEA);
  static const Color darkTextSecondary = Color(0xFFA7BDB4);
  static const Color darkDivider = Color(0xFF2E3D37);
}

/// Adaptive theme helper extension for consistent Light/Dark tokens without duplication.
extension QFThemeColors on BuildContext {
  bool get qfIsDark => Theme.of(this).brightness == Brightness.dark;
  Color get qfBg => qfIsDark ? AppColors.darkBackground : AppColors.lightSubtle;
  Color get qfSurface => qfIsDark ? AppColors.darkSurfaceCard : AppColors.lightSurface;
  Color get qfCard => qfIsDark ? AppColors.darkCard : AppColors.lightCard;
  Color get qfSubtle => qfIsDark ? AppColors.darkSubtle : AppColors.lightSubtle;
  Color get qfBorder => qfIsDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get qfAccessibleBorder => qfIsDark ? AppColors.darkBorder : AppColors.borderAccessibleLight;
  Color get qfDivider => qfIsDark ? AppColors.darkDivider : AppColors.lightDivider;
  Color get qfTextPrimary => qfIsDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  Color get qfTextInk => qfIsDark ? AppColors.darkTextPrimary : AppColors.lightTextInk;
  Color get qfTextSecondary => qfIsDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
  Color get qfBrandHighlight => qfIsDark ? AppColors.primaryTextDark : AppColors.primary;
  Color get qfAccentText => qfIsDark ? AppColors.accent : AppColors.warningTextLight;
  Color get qfSuccessText => qfIsDark ? AppColors.successTextDark : AppColors.successTextLight;
  Color get qfWarningText => qfIsDark ? AppColors.warningTextDark : AppColors.warningTextLight;
  Color get qfErrorText => qfIsDark ? AppColors.errorTextDark : AppColors.errorTextLight;
  Color get qfInfoText => qfIsDark ? AppColors.infoTextDark : AppColors.infoTextLight;
}
