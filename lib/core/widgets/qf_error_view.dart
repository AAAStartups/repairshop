import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'qf_button.dart';

class QFErrorView extends StatelessWidget {
  final String title;
  final String? message;
  final String buttonLabel;
  final VoidCallback? onRetry;
  final IconData icon;

  const QFErrorView({
    super.key,
    this.title = 'Something went wrong',
    this.message = 'Please check your connection and try again.',
    this.buttonLabel = 'Try Again',
    this.onRetry,
    this.icon = Icons.wifi_off_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: context.qfSubtle,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Icon(icon, size: 36, color: context.qfTextSecondary),
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.35,
                      color: context.qfTextPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    message!,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: context.qfTextSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: 24),
                  QFButton(
                    label: buttonLabel,
                    onPressed: onRetry,
                    width: 200,
                    height: 48,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class QFEmptyView extends StatelessWidget {
  final String title;
  final String? message;
  final String? buttonLabel;
  final VoidCallback? onAction;
  final IconData icon;

  const QFEmptyView({
    super.key,
    required this.title,
    this.message,
    this.buttonLabel,
    this.onAction,
    this.icon = Icons.inbox_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(icon, size: 36, color: context.qfWarningText),
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                    color: context.qfTextPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(
                  message!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: context.qfTextSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (buttonLabel != null && onAction != null) ...[
                const SizedBox(height: 24),
                QFButton(
                  label: buttonLabel!,
                  onPressed: onAction,
                  width: 220,
                  height: 48,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
