import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../widgets/qf_phone_auth_card.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Sign In',
        subtitle: 'Access your bookings & warranties',
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: QFResponsiveContainer(
              maxWidth: 480,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: context.qfBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: context.qfIsDark ? 0.25 : 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: QFPhoneAuthCard(
                  title: 'Welcome to kaptonlab',
                  subtitle: 'Verify your mobile number to view orders and manage repairs',
                  verifyButtonLabel: 'Sign In & Continue',
                  onSuccess: () {
                    if (context.canPop()) {
                      context.pop(true);
                    } else {
                      context.go('/home');
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
