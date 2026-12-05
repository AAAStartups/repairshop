import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import 'qf_responsive.dart';

class QFStepIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final String title;
  final String? subtitle;

  const QFStepIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 7,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalSteps < 1 ? 1 : totalSteps;
    final clampedStep = currentStep.clamp(1, safeTotal);
    final stepLabel = 'STEP ${clampedStep.toString().padLeft(2, '0')} / ${safeTotal.toString().padLeft(2, '0')}';

    return Semantics(
      label: 'Step $clampedStep of $safeTotal: $title',
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: context.qfSurface,
          border: Border(
            bottom: BorderSide(color: context.qfDivider, width: 1),
          ),
        ),
        child: QFResponsiveContainer(
          maxWidth: 1080,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Precision hardware segmented hairline bar
              Row(
                children: List.generate(safeTotal, (index) {
                  final stepNum = index + 1;
                  final isActive = stepNum == clampedStep;
                  final isDone = stepNum < clampedStep;
                  final reduceMotion = MediaQuery.disableAnimationsOf(context);
                  return Expanded(
                    child: AnimatedContainer(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      height: isActive ? 4 : 2.5,
                      margin: EdgeInsets.only(right: index < safeTotal - 1 ? 4 : 0),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.accent
                            : (isDone ? context.qfTextPrimary : context.qfBorder),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Text(
                    stepLabel,
                    style: AppTypography.mono(
                      dark: context.qfIsDark,
                      color: context.qfAccentText,
                      size: 10.5,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '/',
                      style: AppTypography.mono(
                        dark: context.qfIsDark,
                        color: context.qfTextSecondary,
                        size: 10.5,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        dark: context.qfIsDark,
                        color: context.qfTextPrimary,
                        size: 10.5,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTypography.caption(
                          dark: context.qfIsDark,
                          color: context.qfTextSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
