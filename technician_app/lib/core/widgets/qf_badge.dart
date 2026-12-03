import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'qf_animated_pulse.dart';

enum QFBadgeVariant { success, warning, error, info, primary, accent, neutral }

class QFBadge extends StatelessWidget {
  final String label;
  final QFBadgeVariant variant;
  final IconData? icon;
  final bool filled;
  final bool isPulsing;

  const QFBadge({
    super.key,
    required this.label,
    this.variant = QFBadgeVariant.primary,
    this.icon,
    this.filled = false,
    this.isPulsing = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    Color bgColor;
    Color textColor;

    switch (variant) {
      case QFBadgeVariant.success:
        bgColor = filled
            ? (isDark ? AppColors.successTextDark : AppColors.successTextLight)
            : (isDark ? AppColors.successTextDark : AppColors.success).withValues(alpha: 0.12);
        textColor = filled
            ? (isDark ? AppColors.black : Colors.white)
            : (isDark ? AppColors.successTextDark : AppColors.successTextLight);
        break;
      case QFBadgeVariant.warning:
        bgColor = filled
            ? AppColors.accent
            : AppColors.accent.withValues(alpha: isDark ? 0.16 : 0.10);
        textColor = filled
            ? AppColors.black
            : (isDark ? AppColors.warningTextDark : AppColors.warningTextLight);
        break;
      case QFBadgeVariant.error:
        bgColor = filled
            ? (isDark ? AppColors.errorTextDark : AppColors.errorTextLight)
            : (isDark ? AppColors.errorTextDark : AppColors.error).withValues(alpha: 0.12);
        textColor = filled
            ? (isDark ? AppColors.black : Colors.white)
            : (isDark ? AppColors.errorTextDark : AppColors.errorTextLight);
        break;
      case QFBadgeVariant.info:
        bgColor = filled
            ? (isDark ? AppColors.infoTextDark : AppColors.infoTextLight)
            : (isDark ? AppColors.infoTextDark : AppColors.info).withValues(alpha: 0.12);
        textColor = filled
            ? (isDark ? AppColors.black : Colors.white)
            : (isDark ? AppColors.infoTextDark : AppColors.infoTextLight);
        break;
      case QFBadgeVariant.accent:
        bgColor = filled
            ? AppColors.accent
            : AppColors.accent.withValues(alpha: isDark ? 0.18 : 0.10);
        textColor = filled
            ? AppColors.black
            : (isDark ? AppColors.warningTextDark : AppColors.accentAccessibleLight);
        break;
      case QFBadgeVariant.neutral:
        bgColor = context.qfSubtle;
        textColor = context.qfTextSecondary;
        break;
      default:
        bgColor = filled
            ? (isDark ? AppColors.darkTextPrimary : AppColors.primary)
            : (isDark ? AppColors.darkSubtle : AppColors.lightSubtle);
        textColor = filled
            ? (isDark ? AppColors.darkBackground : Colors.white)
            : context.qfBrandHighlight;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: filled ? null : Border.all(color: context.qfBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isPulsing) ...[
            ExcludeSemantics(
              child: QFAnimatedPulse(
                size: 6.0,
                glowRadius: 10.0,
                color: textColor,
                showCoreGlow: true,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            ExcludeSemantics(child: Icon(icon, size: 12, color: textColor)),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'SpaceMono',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
