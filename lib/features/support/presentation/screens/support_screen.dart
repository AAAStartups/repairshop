import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  Future<void> _launchSupportUri(
    BuildContext context,
    Uri uri, {
    required String fallbackMessage,
  }) async {
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched || !context.mounted) return;
    } catch (_) {}
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(fallbackMessage),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  final List<Map<String, String>> _faqs = const [
    {
      'q': 'How long does a smartphone/laptop repair typically take?',
      'a': 'Most common repairs (display, battery, charging ports) are completed within 2 to 4 hours. Logic board chip-level diagnostics take 24 to 48 hours with live status updates at every stage.',
    },
    {
      'q': 'What is covered under the 180-Day KaptonLab Guarantee?',
      'a': 'All replacement parts installed by KaptonLab carry up to a 180-day guarantee against manufacturing defects, touch responsiveness issues, or premature degradation at zero cost.',
    },
    {
      'q': 'Is doorstep pickup and return delivery really 100% free?',
      'a': 'Yes, completely free across all supported pin codes. Even if you choose not to proceed with the repair post-diagnosis, return delivery is free.',
    },
    {
      'q': 'When do I have to make the payment?',
      'a': 'Zero advance payment is required. You pay only after your device is repaired, delivered back to your doorstep, and verified by you.',
    },
    {
      'q': 'How is my device protected during transit and in the lab?',
      'a': 'Every device is barcoded, sealed in an ESD tamper-proof pouch, and transit-insured up to ₹50,000. All bench procedures are recorded under HD CCTV.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final stackActions = MediaQuery.textScalerOf(context).scale(1.0) >= 1.5;

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Customer Concierge',
        subtitle: 'Instant support & service guarantees',
      ),
      body: SafeArea(
        top: false,
        child: QFResponsiveContainer(
          maxWidth: 820,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Studio Concierge Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.darkCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.darkBorder),
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
                        ),
                        child: const Icon(Icons.headset_mic_rounded, color: AppColors.accent, size: 22),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Direct Concierge Support',
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'CALLBACK RESPONSE < 3 MIN',
                            style: TextStyle(
                              fontFamily: 'SpaceMono',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              if (stackActions) ...[
                _SupportActionCard(
                  icon: Icons.phone_in_talk_rounded,
                  iconColor: context.qfBrandHighlight,
                  title: 'Call Support',
                  subtitle: '9 AM - 9 PM daily',
                  onTap: () => _launchSupportUri(
                    context,
                    Uri(scheme: 'tel', path: '1800419349'),
                    fallbackMessage: 'KaptonLab toll-free helpline: 1800-419-FIX (1800-419-349)',
                  ),
                ),
                const SizedBox(height: 12),
                _SupportActionCard(
                  icon: Icons.chat_bubble_rounded,
                  iconColor: context.qfSuccessText,
                  title: 'WhatsApp Chat',
                  subtitle: 'Instant specialist reply',
                  onTap: () => _launchSupportUri(
                    context,
                    Uri.parse(
                      'https://wa.me/918004193490?text=Hi%20KaptonLab%2C%20I%20need%20help%20with%20a%20device%20repair.',
                    ),
                    fallbackMessage: 'WhatsApp Concierge: +91 80041 93490',
                  ),
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: _SupportActionCard(
                        icon: Icons.phone_in_talk_rounded,
                        iconColor: context.qfBrandHighlight,
                        title: 'Call Support',
                        subtitle: '9 AM - 9 PM daily',
                        onTap: () => _launchSupportUri(
                          context,
                          Uri(scheme: 'tel', path: '1800419349'),
                          fallbackMessage: 'KaptonLab toll-free helpline: 1800-419-FIX (1800-419-349)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SupportActionCard(
                        icon: Icons.chat_bubble_rounded,
                        iconColor: context.qfSuccessText,
                        title: 'WhatsApp Chat',
                        subtitle: 'Instant specialist reply',
                        onTap: () => _launchSupportUri(
                          context,
                          Uri.parse(
                            'https://wa.me/918004193490?text=Hi%20KaptonLab%2C%20I%20need%20help%20with%20a%20device%20repair.',
                          ),
                          fallbackMessage: 'WhatsApp Concierge: +91 80041 93490',
                        ),
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 22),

              Semantics(
                header: true,
                child: Text(
                  'Frequently Asked Questions',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: context.qfTextPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              ..._faqs.map(
                (faq) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: context.qfCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: context.qfBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        iconColor: context.qfBrandHighlight,
                        collapsedIconColor: context.qfTextSecondary,
                        title: Text(
                          faq['q']!,
                          style: TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.qfTextPrimary,
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Text(
                              faq['a']!,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: context.qfTextSecondary,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    Text(
                      'Ready to get your device repaired?',
                      style: AppTypography.title(dark: context.qfIsDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '30-MIN DOORSTEP DISPATCH AVAILABLE TODAY',
                      style: AppTypography.mono(
                        dark: context.qfIsDark,
                        color: context.qfTextSecondary,
                        size: 10.5,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    QFPressable(
                      onTap: () => context.push('/select-brand'),
                      semanticLabel: 'Start Repair Booking',
                      excludeChildSemantics: true,
                      focusBorderRadius: 14,
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: context.qfPrimaryCtaBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            'Start Repair Booking',
                            style: AppTypography.button(color: context.qfPrimaryCtaFg),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportActionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SupportActionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return QFPressable(
      onTap: onTap,
      semanticLabel: '$title, $subtitle',
      excludeChildSemantics: true,
      focusBorderRadius: 18,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.qfCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.qfBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: context.qfTextPrimary,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: context.qfTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
