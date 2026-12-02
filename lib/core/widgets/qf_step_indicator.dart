import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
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
    final isDark = context.qfIsDark;
    final passedColor = isDark ? AppColors.primaryTextDark : AppColors.primary;
    final pendingColor = isDark ? AppColors.darkSubtle : AppColors.lightBorder;
    final semanticLabel = 'Step $currentStep of $totalSteps: $title${subtitle != null ? ', $subtitle' : ''}';

    return Semantics(
      header: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: context.qfSurface,
          border: Border(bottom: BorderSide(color: context.qfDivider)),
        ),
        child: QFResponsiveContainer(
          maxWidth: 1040,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: List.generate(totalSteps, (index) {
                  final step = index + 1;
                  final isPassed = step < currentStep;
                  final isCurrent = step == currentStep;

                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: isPassed
                            ? passedColor
                            : (isCurrent ? AppColors.accent : pendingColor),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'STEP $currentStep OF $totalSteps • ${title.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: context.qfTextSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: context.qfBrandHighlight,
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
