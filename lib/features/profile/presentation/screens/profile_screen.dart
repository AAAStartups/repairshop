import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/qf_phone_auth_card.dart';
import '../../../booking/data/booking_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'QF';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _showInfoSheet(BuildContext context, {required String title, required String body}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        decoration: BoxDecoration(
          color: ctx.qfSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: QFResponsiveContainer(
            maxWidth: 540,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ctx.qfTextPrimary,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: ctx.qfTextSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: ctx.qfTextSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                  QFButton(
                    label: 'Got It',
                    height: 48,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }

  Future<void> _showEditProfileSheet(
    BuildContext context,
    WidgetRef ref, {
    required String currentName,
    String? currentEmail,
  }) async {
    final nameCtrl = TextEditingController(text: currentName == 'QuickFix Member' ? '' : currentName);
    final emailCtrl = TextEditingController(text: currentEmail ?? '');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          decoration: BoxDecoration(
            color: ctx.qfSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: QFResponsiveContainer(
              maxWidth: 540,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Edit Member Profile',
                          style: TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ctx.qfTextPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close_rounded, color: ctx.qfTextSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      hintText: 'Enter your name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email (Optional)',
                      hintText: 'name@example.com',
                    ),
                  ),
                  const SizedBox(height: 18),
                  QFButton(
                    label: 'Save Profile',
                    variant: QFButtonVariant.accent,
                    height: 50,
                    isLoading: saving,
                    onPressed: saving
                        ? null
                        : () async {
                            final name = nameCtrl.text.trim();
                            if (name.length < 2) return;
                            setSheetState(() => saving = true);
                            final ok = await ref.read(authProvider.notifier).updateProfile(
                                  fullName: name,
                                  email: emailCtrl.text.trim(),
                                );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(ok ? 'Profile updated.' : 'Could not update profile.'),
                                backgroundColor: ok ? AppColors.primary : context.qfErrorText,
                              ),
                            );
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _showSavedAddressesSheet(BuildContext context, WidgetRef ref) async {
    final lineCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String label = 'Home';
    bool adding = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final addresses = ref.watch(savedAddressesProvider).valueOrNull ?? const [];
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
            decoration: BoxDecoration(
              color: ctx.qfSurface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: QFResponsiveContainer(
                maxWidth: 560,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Saved Pickup Addresses',
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: ctx.qfTextPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () => Navigator.pop(ctx),
                            icon: Icon(Icons.close_rounded, color: ctx.qfTextSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (addresses.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No saved addresses yet. Add one below for 1-tap pickup checkout.',
                            style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: ctx.qfTextSecondary),
                          ),
                        )
                      else
                        ...addresses.map((a) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ctx.qfCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: ctx.qfBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.location_on_rounded, size: 18, color: ctx.qfAccentText),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (a['label'] ?? 'Home').toString(),
                                        style: TextStyle(
                                          fontFamily: 'SpaceGrotesk',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: ctx.qfTextPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${a['addressLine1'] ?? ''}, ${a['city'] ?? ''} - ${a['postalCode'] ?? ''}',
                                        style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: ctx.qfTextSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      const SizedBox(height: 12),
                      Text(
                        'Add New Address',
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ctx.qfTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['Home', 'Work', 'Other'].map((tag) {
                          return ChoiceChip(
                            label: Text(tag),
                            selected: label == tag,
                            onSelected: (_) => setSheetState(() => label = tag),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: lineCtrl,
                        decoration: const InputDecoration(labelText: 'Flat / Street Address'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: cityCtrl,
                              decoration: const InputDecoration(labelText: 'City'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: pinCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Pincode'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      QFButton(
                        label: 'Save Address',
                        variant: QFButtonVariant.accent,
                        height: 48,
                        isLoading: adding,
                        onPressed: adding
                            ? null
                            : () async {
                                if (lineCtrl.text.trim().length < 3 ||
                                    cityCtrl.text.trim().length < 2 ||
                                    pinCtrl.text.trim().length < 4) {
                                  return;
                                }
                                setSheetState(() => adding = true);
                                final ok = await ref.read(authRepositoryProvider).saveAddress(
                                      label: label,
                                      addressLine1: lineCtrl.text.trim(),
                                      city: cityCtrl.text.trim(),
                                      postalCode: pinCtrl.text.trim(),
                                    );
                                if (!ctx.mounted) return;
                                setSheetState(() => adding = false);
                                if (ok) {
                                  lineCtrl.clear();
                                  cityCtrl.clear();
                                  pinCtrl.clear();
                                  ref.invalidate(savedAddressesProvider);
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    lineCtrl.dispose();
    cityCtrl.dispose();
    pinCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);

    if (!auth.isAuthenticated) {
      return Scaffold(
        backgroundColor: context.qfBg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: QFResponsiveContainer(
                maxWidth: 480,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: context.qfBrandHighlight.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.person_rounded, size: 40, color: context.qfBrandHighlight),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      child: Text(
                        'Guest Mode Active',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: context.qfTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in with your mobile number to view orders, warranty cards, and doorstep technician tracking.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        color: context.qfTextSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: context.qfCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: context.qfBorder),
                      ),
                      child: const QFPhoneAuthCard(
                        title: 'Sign in with Mobile',
                        subtitle: 'Quick verification with one-time SMS passcode',
                        verifyButtonLabel: 'Verify & Sign In',
                      ),
                    ),
                    const SizedBox(height: 16),
                    _AppearanceCard(themeMode: themeMode, ref: ref),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bookings = ref.watch(userBookingsProvider).valueOrNull ?? [];
    final savedAddresses = ref.watch(savedAddressesProvider).valueOrNull ?? [];
    final activeCount = bookings.where((b) {
      final st = (b['status'] ?? '').toString().toUpperCase();
      return st != 'DELIVERED' && st != 'COMPLETED' && st != 'CANCELLED';
    }).length;
    final completedCount = bookings.where((b) {
      final st = (b['status'] ?? '').toString().toUpperCase();
      return st == 'DELIVERED' || st == 'COMPLETED';
    }).length;

    final userName = auth.user?.name ?? 'QuickFix Member';
    final userPhone = auth.user?.phone ?? '';

    final menuItems = [
      {'id': 'personal', 'icon': Icons.person_outline_rounded, 'title': 'Edit Member Profile', 'badge': null},
      {'id': 'addresses', 'icon': Icons.bookmark_outline_rounded, 'title': 'Saved Pickup Addresses', 'badge': '${savedAddresses.length}'},
      {'id': 'orders', 'icon': Icons.receipt_long_rounded, 'title': 'Invoices & Repair History', 'badge': '${bookings.length}'},
      {'id': 'warranty', 'icon': Icons.verified_user_outlined, 'title': '180-Day Warranty Policy', 'badge': 'Active'},
      {'id': 'support', 'icon': Icons.headset_mic_rounded, 'title': 'Dedicated Concierge Support', 'badge': '24/7 Priority'},
      {'id': 'security', 'icon': Icons.security_rounded, 'title': 'Data Privacy & Zero-Wipe Security', 'badge': null},
      {'id': 'terms', 'icon': Icons.description_outlined, 'title': 'Terms of Service', 'badge': null},
    ];

    return Scaffold(
      backgroundColor: context.qfBg,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header Hero Banner
            Container(
              padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.darkCard, AppColors.darkBackground],
                ),
                border: Border(bottom: BorderSide(color: AppColors.darkBorder)),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: QFResponsiveContainer(
                maxWidth: 760,
                child: Column(
                  children: [
                    Row(
                      children: [
                        ExcludeSemantics(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                _initials(userName),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'MEMBER',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (userPhone.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  userPhone,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.84),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        _MetricPill(label: 'Total Repairs', value: '${bookings.length}'),
                        const SizedBox(width: 8),
                        _MetricPill(label: 'Active Orders', value: '$activeCount Live', highlight: true),
                        const SizedBox(width: 8),
                        _MetricPill(label: 'Completed', value: '$completedCount'),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            QFResponsiveContainer(
              maxWidth: 760,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              child: Column(
                children: [
                  _AppearanceCard(themeMode: themeMode, ref: ref),
                  const SizedBox(height: 14),

                  // Menu List
                  Container(
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Column(
                      children: menuItems.asMap().entries.map((entry) {
                        final item = entry.value;
                        final isLast = entry.key == menuItems.length - 1;
                        final badge = item['badge'] as String?;

                        return Column(
                          children: [
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              leading: ExcludeSemantics(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: context.qfBrandHighlight.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    item['icon'] as IconData,
                                    size: 20,
                                    color: context.qfBrandHighlight,
                                  ),
                                ),
                              ),
                              title: Text(
                                item['title'] as String,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfTextPrimary,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (badge != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: context.qfSubtle,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        badge,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: context.qfTextSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  ExcludeSemantics(
                                    child: Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      color: context.qfTextSecondary,
                                      size: 14,
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () {
                                switch (item['id']) {
                                  case 'orders':
                                    context.go('/orders');
                                    break;
                                  case 'support':
                                    context.go('/support');
                                    break;
                                  case 'personal':
                                    _showEditProfileSheet(
                                      context,
                                      ref,
                                      currentName: userName,
                                      currentEmail: auth.user?.email,
                                    );
                                    break;
                                  case 'addresses':
                                    _showSavedAddressesSheet(context, ref);
                                    break;
                                  case 'warranty':
                                    _showInfoSheet(
                                      context,
                                      title: '180-Day QuickFix Warranty',
                                      body: 'Every replacement component is protected for up to 180 days against manufacturing defects and touch calibration failures with free doorstep pickup.',
                                    );
                                    break;
                                  case 'security':
                                    _showInfoSheet(
                                      context,
                                      title: 'Data Privacy & Zero-Wipe Security',
                                      body: 'QuickFix technicians do not request personal passwords when Maintenance/Repair Mode is enabled, and every device is sealed in a barcoded ESD pouch.',
                                    );
                                    break;
                                  case 'terms':
                                    _showInfoSheet(
                                      context,
                                      title: 'Terms of Service',
                                      body: 'Zero advance payment applies to all bookings. Final billing is processed only after post-repair quality verification at your doorstep.',
                                    );
                                    break;
                                }
                              },
                            ),
                            if (!isLast) Divider(indent: 68, height: 1, color: context.qfDivider),
                          ],
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 14),

                  QFPressable(
                    onTap: () => context.push('/technician'),
                    semanticLabel: 'Switch to Technician Field Portal',
                    excludeChildSemantics: true,
                    focusBorderRadius: 16,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.darkCard,
                        border: Border.all(color: AppColors.darkBorder),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.engineering_rounded, color: AppColors.accent, size: 20),
                          SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Switch to Technician Field Portal',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  QFPressable(
                    onTap: () => ref.read(authProvider.notifier).logout(),
                    semanticLabel: 'Sign Out',
                    excludeChildSemantics: true,
                    focusBorderRadius: 16,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.qfCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.qfErrorText.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded, color: context.qfErrorText, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Sign Out',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: context.qfErrorText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceCard extends StatelessWidget {
  final ThemeMode themeMode;
  final WidgetRef ref;

  const _AppearanceCard({required this.themeMode, required this.ref});

  @override
  Widget build(BuildContext context) {
    const options = [
      {'mode': ThemeMode.system, 'label': 'System', 'icon': Icons.brightness_auto_rounded},
      {'mode': ThemeMode.light, 'label': 'Light', 'icon': Icons.light_mode_rounded},
      {'mode': ThemeMode.dark, 'label': 'Dark', 'icon': Icons.dark_mode_rounded},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.qfCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.qfBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'App Appearance',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: context.qfTextPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((opt) {
              final mode = opt['mode'] as ThemeMode;
              final isSelected = themeMode == mode;
              final label = opt['label'] as String;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: QFPressable(
                    onTap: () => ref.read(themeProvider.notifier).setTheme(mode),
                    selected: isSelected,
                    semanticLabel: '$label appearance theme',
                    excludeChildSemantics: true,
                    focusBorderRadius: 12,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : context.qfSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppColors.accent : context.qfBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            opt['icon'] as IconData,
                            size: 16,
                            color: isSelected ? AppColors.accent : context.qfTextPrimary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isSelected ? Colors.white : context.qfTextPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _MetricPill({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: MergeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: highlight ? AppColors.darkSubtle : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlight ? AppColors.accent : AppColors.darkBorder,
            ),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: highlight ? AppColors.accent : Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  color: Colors.white.withValues(alpha: 0.84),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
