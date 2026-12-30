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
import 'admin_auth_controller.dart';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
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
    final auth = ref.watch(adminAuthProvider);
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
                  tag: 'PRIVILEGED ACCESS',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const KaptonLogoMark(size: 46, badge: 'OPS'),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'OPERATIONS CONTROL CENTER',
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    color: context.qfAccentText,
                                    size: 10.5,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text('Admin Sign In', style: AppTypography.title(dark: isDark)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Restricted to registered Fixilex ADMIN accounts. Manage orders, technician assignments, and fleet onboarding.',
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
                              : ref.read(adminAuthProvider.notifier).sendOtp(_phoneCtrl.text),
                          style: AppTypography.bodyMedium(dark: isDark),
                          decoration: const InputDecoration(
                            labelText: 'Registered Admin Phone',
                            hintText: 'e.g. 98XXXXXX10',
                            prefixIcon: Icon(Icons.security_rounded),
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
                                  ref.read(adminAuthProvider.notifier).sendOtp(_phoneCtrl.text);
                                },
                        ),
                        TextButton(
                          onPressed: auth.isLoading ? null : () {
                            _otpCtrl.clear();
                            ref.read(adminAuthProvider.notifier).enterExistingCode(_phoneCtrl.text);
                          },
                          child: const Text('I already have an OTP'),
                        ),
                      ] else ...[
                        Text(
                          'Enter the latest 6-digit admin OTP. Codes expire after 5 minutes.',
                          style: AppTypography.bodyMedium(dark: isDark),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                          label: 'Verify & Enter Console',
                          variant: QFButtonVariant.accent,
                          isLoading: auth.isLoading,
                          onPressed: auth.isLoading
                              ? null
                              : () {
                                  HapticFeedback.mediumImpact();
                                  ref.read(adminAuthProvider.notifier).verifyOtp(_otpCtrl.text);
                                },
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: auth.isLoading ? null : () {
                            _otpCtrl.clear();
                            ref.read(adminAuthProvider.notifier).resetOtpStep();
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
                            border: Border.all(color: context.qfErrorText.withValues(alpha: 0.4)),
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
                  maxWidth: 940,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          children: [
                            QFBentoTile(
                              tone: QFBentoTone.obsidian,
                              borderRadius: 22,
                              padding: const EdgeInsets.all(24),
                              tag: 'FIXILEX OPS STUDIO',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const KaptonLogoMark(size: 52, badge: 'OPS'),
                                  const SizedBox(height: 18),
                                  Text(
                                    'Live Operations Command.',
                                    style: AppTypography.display(
                                      dark: true,
                                      color: AppColors.darkTextPrimary,
                                    ).copyWith(fontSize: 28, height: 1.12),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Monitor live bookings, assign field vans, tune OEM repair SKU pricing, and manage technician access in real time.',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      height: 1.5,
                                      color: AppColors.darkTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: QFBentoTile(
                                    tone: QFBentoTone.subtle,
                                    borderRadius: 16,
                                    padding: const EdgeInsets.all(14),
                                    tag: 'CATALOG MATRIX',
                                    child: Text('21 Brands', style: AppTypography.title(dark: isDark)),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: QFBentoTile(
                                    tone: QFBentoTone.accent,
                                    borderRadius: 16,
                                    padding: const EdgeInsets.all(14),
                                    tag: 'SYNC ENGINE',
                                    child: Text(
                                      'Live Pricing',
                                      style: AppTypography.title(dark: isDark, color: context.qfAccentText),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(flex: 6, child: loginCard),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
