import 'package:flutter/material.dart';

/// Direction A1 — Industrial Hardware Studio (Nothing × Teenage Engineering × Apple Hardware).
/// Engineered around pure achromatic surfaces (Matte Ceramic & Obsidian Studio) paired with
/// one surgical Safety Orange (#FF4D00) accent and WCAG 2.1 AA >= 4.5:1 text contrast.
class AppColors {
  // Brand & Core Studio Ink
  static const Color primary = Color(0xFF0D0E0C); // Carbon Titanium Ink (Light primary CTA & headings)
  static const Color primaryLight = Color(0xFF232521);
  static const Color primaryDark = Color(0xFF050504);

  // Surgical Hardware Accent (Safety Orange)
  static const Color accent = Color(0xFFFF4D00); // Safety Orange (#FF4D00 — 5.9:1 vs #09090B)
  static const Color accentLight = Color(0xFFFF6D2E);
  static const Color accentDark = Color(0xFFA83200); // Accessible orange text on light & tinted pills (>=5.4:1)
  static const Color accentAccessibleLight = Color(0xFFA83200);

  // Neutrals
  static const Color darkSurface = Color(0xFF18181C);
  static const Color muted = Color(0xFF5B5E57); // Slate Titanium (6.4:1 on #FFFFFF, 5.9:1 on #F6F6F4)
  static const Color background = Color(0xFFF6F6F4); // Matte Ceramic Canvas
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF09090B); // Obsidian Ink

  // Status
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF2563EB);

  // WCAG AA Accessible Semantic Text Tokens
  static const Color successTextLight = Color(0xFF0E6B40);
  static const Color successTextDark = Color(0xFF34D399);
  static const Color warningTextLight = Color(0xFFA83200);
  static const Color warningTextDark = Color(0xFFFF7A3D);
  static const Color errorTextLight = Color(0xFFB91C1C);
  static const Color errorTextDark = Color(0xFFFCA5A5);
  static const Color infoTextLight = Color(0xFF1D4ED8);
  static const Color infoTextDark = Color(0xFF93C5FD);
  static const Color primaryTextDark = Color(0xFFFAFAFA);
  static const Color textSecondaryAccessibleLight = Color(0xFF5B5E57);
  static const Color borderAccessibleLight = Color(0xFF72746C);
  static const Color borderAccessibleDark = Color(0xFF52525E);

  // Light Mode — "Matte Ceramic"
  static const Color lightBackground = Color(0xFFF6F6F4);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSubtle = Color(0xFFEDEDE9);
  static const Color lightBorder = Color(0xFFE2E2DC);
  static const Color lightDivider = Color(0xFFE2E2DC);
  static const Color lightTextPrimary = Color(0xFF0D0E0C);
  static const Color lightTextInk = Color(0xFF0D0E0C);
  static const Color lightTextSecondary = Color(0xFF5B5E57);

  // Dark Mode — "Obsidian Studio"
  static const Color darkBackground = Color(0xFF09090B);
  static const Color darkSurfaceCard = Color(0xFF111114);
  static const Color darkCard = Color(0xFF18181C);
  static const Color darkSubtle = Color(0xFF222227);
  static const Color darkBorder = Color(0xFF2A2A32);
  static const Color darkDivider = Color(0xFF222227);
  static const Color darkTextPrimary = Color(0xFFFAFAFA);
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
}

/// Adaptive theme color helper extension on BuildContext.
/// Automatically resolves Light ("Matte Ceramic") vs Dark ("Obsidian Studio") tokens.
extension QFThemeColors on BuildContext {
  bool get qfIsDark => Theme.of(this).brightness == Brightness.dark;
  Color get qfBg => qfIsDark ? AppColors.darkBackground : AppColors.lightBackground;
  Color get qfSurface => qfIsDark ? AppColors.darkSurfaceCard : AppColors.lightSurface;
  Color get qfCard => qfIsDark ? AppColors.darkCard : AppColors.lightCard;
  Color get qfSubtle => qfIsDark ? AppColors.darkSubtle : AppColors.lightSubtle;
  Color get qfBorder => qfIsDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get qfAccessibleBorder =>
      qfIsDark ? AppColors.borderAccessibleDark : AppColors.borderAccessibleLight;
  Color get qfDivider => qfIsDark ? AppColors.darkDivider : AppColors.lightDivider;
  Color get qfTextPrimary => qfIsDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  Color get qfTextInk => qfIsDark ? AppColors.darkTextPrimary : AppColors.lightTextInk;
  Color get qfTextSecondary =>
      qfIsDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
  Color get qfBrandHighlight => qfIsDark ? AppColors.primaryTextDark : AppColors.primary;
  Color get qfAccentText => qfIsDark ? AppColors.accent : AppColors.accentAccessibleLight;
  Color get qfPrimaryCtaBg => qfIsDark ? AppColors.darkTextPrimary : AppColors.primary;
  Color get qfPrimaryCtaFg => qfIsDark ? AppColors.darkBackground : AppColors.white;
  Color get qfSuccessText => qfIsDark ? AppColors.successTextDark : AppColors.successTextLight;
  Color get qfWarningText => qfIsDark ? AppColors.warningTextDark : AppColors.warningTextLight;
  Color get qfErrorText => qfIsDark ? AppColors.errorTextDark : AppColors.errorTextLight;
  Color get qfInfoText => qfIsDark ? AppColors.infoTextDark : AppColors.infoTextLight;

  // Hardware-Studio Bento Surface Tokens
  Color get qfCardElevated => qfIsDark ? const Color(0xFF1E1E24) : AppColors.white;
  Color get qfSurfaceMuted => qfIsDark ? const Color(0xFF141418) : const Color(0xFFF1F1ED);
  Color get qfHeroSurface => const Color(0xFF0E0E12);
  Color get qfHeroBorder => const Color(0xFF282832);
  Color get qfAccentSurface =>
      AppColors.accent.withValues(alpha: qfIsDark ? 0.16 : 0.08);
  Color get qfAccentBorder =>
      AppColors.accent.withValues(alpha: qfIsDark ? 0.45 : 0.36);
}
