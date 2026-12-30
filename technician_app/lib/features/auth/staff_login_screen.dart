import 'package:fixilex_live/repair_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/kapton_logo.dart';
import '../../core/widgets/qf_bento_tile.dart';
import '../../core/widgets/qf_button.dart';
import '../../core/widgets/qf_responsive.dart';
import 'staff_auth_controller.dart';

class StaffLoginScreen extends ConsumerStatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  ConsumerState<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends ConsumerState<StaffLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(staffAuthProvider);
    final isDark = context.qfIsDark;

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: AppBar(
        backgroundColor: context.qfSurface,
        elevation: 0,
        title: KaptonWordmark(fontSize: 19, dark: isDark),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: context.qfTextPrimary,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: context.qfDivider),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 860;
                final loginCard = QFBentoTile(
                  tone: QFBentoTone.elevated,
                  borderRadius: 22,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const KaptonLogoMark(size: 46, badge: 'PRO'),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'FIXILEX PRO',
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    color: context.qfAccentText,
                                    size: 12,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Technician sign in',
                                  style: AppTypography.title(dark: isDark),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Use your registered technician number to receive a one-time code.',
                        style: AppTypography.bodyMedium(dark: isDark).copyWith(
                          color: context.qfTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (!auth.otpSent) ...[
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => auth.isLoading
                              ? null
                              : ref
                                  .read(staffAuthProvider.notifier)
                                  .sendOtp(_phoneCtrl.text),
                          style: AppTypography.bodyMedium(dark: isDark),
                          decoration: const InputDecoration(
                            labelText: 'Registered Technician Phone',
                            hintText: 'e.g. 98XXXXXX10',
                            prefixIcon: Icon(Icons.phone_android_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        QFButton(
                          label: 'Send OTP to Sign In',
                          variant: QFButtonVariant.accent,
                          isLoading: auth.isLoading,
                          onPressed: auth.isLoading
                              ? null
                              : () {
                                  HapticFeedback.lightImpact();
                                  ref
                                      .read(staffAuthProvider.notifier)
                                      .sendOtp(_phoneCtrl.text);
                                },
                        ),
                      ] else ...[
                        Text(
                          'Enter the 6-digit OTP sent to your registered number',
                          style: AppTypography.bodyMedium(dark: isDark),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          style: AppTypography.mono(
                            dark: isDark,
                            size: 18,
                            letterSpacing: 6,
                          ),
                          decoration: const InputDecoration(
                            labelText: '6-Digit OTP',
                            hintText: 'Enter code',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        QFButton(
                          label: 'Verify & Open Dispatch',
                          variant: QFButtonVariant.accent,
                          isLoading: auth.isLoading,
                          onPressed: auth.isLoading
                              ? null
                              : () {
                                  HapticFeedback.mediumImpact();
                                  ref
                                      .read(staffAuthProvider.notifier)
                                      .verifyOtp(_otpCtrl.text);
                                },
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            _otpCtrl.clear();
                            ref.read(staffAuthProvider.notifier).resetOtpStep();
                          },
                          child: const Text('Use different phone number'),
                        ),
                      ],
                      if (auth.error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.qfErrorText.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color:
                                    context.qfErrorText.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            auth.error!,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: context.qfErrorText,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );

                if (!isWide) {
                  return QFResponsiveContainer(maxWidth: 460, child: loginCard);
                }

                return QFResponsiveContainer(
                    maxWidth: 960,
                    child: Row(children: [
                      Expanded(
                          child: RepairBanner(
                              title: 'Field service',
                              subtitle:
                                  'See your next pickup, update repairs and complete handovers.')),
                      const SizedBox(width: 24),
                      Expanded(child: loginCard)
                    ]));
              },
            ),
          ),
        ),
      ),
    );
  }
}
