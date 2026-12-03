import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../catalog/data/catalog_repository.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _scanController;
  late final AnimationController _progressController;
  late final Animation<double> _emblemScale;
  late final Animation<double> _entryOpacity;
  late final Animation<Offset> _textSlide;

  Timer? _launchTimer;
  Timer? _scanStartTimer;

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kIsWeb ? 220 : 580),
    );
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kIsWeb ? 200 : 1050),
    );

    _emblemScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOutBack),
    );
    _entryOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
      CurvedAnimation(parent: _entryController, curve: Curves.easeOutCubic),
    );

    _startLaunchSequence();
  }

  void _startLaunchSequence() {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    // Pre-fetch catalog immediately so Home renders instantly on launch
    ref.read(popularRepairsProvider);
    ref.read(brandsListProvider);
    ref.read(flagshipModelsProvider);

    _entryController.forward();
    _progressController.forward();

    if (kIsWeb) {
      _launchTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) context.go('/home');
      });
      return;
    }

    _scanStartTimer = Timer(const Duration(milliseconds: 120), () {
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        _scanController.repeat(reverse: true);
      }
    });

    _launchTimer = Timer(const Duration(milliseconds: 1120), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    _scanStartTimer?.cancel();
    _entryController.dispose();
    _scanController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: SafeArea(
        child: Stack(
          children: [
            // Subtle precision studio radial glow
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.18),
                      radius: 0.85,
                      colors: [
                        AppColors.accent.withValues(alpha: 0.09),
                        AppColors.darkBackground,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: AnimatedBuilder(
                  animation: _entryController,
                  builder: (context, child) {
                    return Opacity(
                      opacity: reduceMotion ? 1.0 : _entryOpacity.value,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: reduceMotion ? 1.0 : _emblemScale.value,
                            child: _PrecisionHardwareEmblem(
                              scanAnimation: reduceMotion ? kAlwaysDismissedAnimation : _scanController,
                            ),
                          ),
                          const SizedBox(height: 28),
                          SlideTransition(
                            position: reduceMotion
                                ? const AlwaysStoppedAnimation(Offset.zero)
                                : _textSlide,
                            child: Column(
                              children: [
                                Semantics(
                                  header: true,
                                  child: RichText(
                                    text: const TextSpan(
                                      style: TextStyle(
                                        fontFamily: 'SpaceGrotesk',
                                        fontSize: 40,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.darkTextPrimary,
                                        letterSpacing: -1.3,
                                      ),
                                      children: [
                                        TextSpan(text: 'quickfix'),
                                        TextSpan(
                                          text: '.',
                                          style: TextStyle(color: AppColors.accent),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '30-Minute Doorstep Phone Repair',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.darkTextSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(48, 0, 48, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: AnimatedBuilder(
                    animation: _progressController,
                    builder: (_, __) {
                      return LinearProgressIndicator(
                        value: reduceMotion ? 1.0 : _progressController.value,
                        minHeight: 3,
                        backgroundColor: AppColors.darkSubtle,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'OEM CERTIFIED PARTS • 180-DAY WARRANTY',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'SpaceMono',
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.9,
                  color: AppColors.darkTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrecisionHardwareEmblem extends StatelessWidget {
  final Animation<double> scanAnimation;

  const _PrecisionHardwareEmblem({required this.scanAnimation});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 118,
      height: 118,
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.darkBorder, width: 1.4),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: scanAnimation,
            builder: (_, __) {
              return CustomPaint(
                size: const Size(118, 118),
                painter: _HardwareReticlePainter(scanProgress: scanAnimation.value),
              );
            },
          ),
          // Status LED
          Positioned(
            top: 16,
            right: 16,
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HardwareReticlePainter extends CustomPainter {
  final double scanProgress;

  _HardwareReticlePainter({required this.scanProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final bracketPaint = Paint()
      ..color = AppColors.darkTextSecondary.withValues(alpha: 0.45)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const pad = 18.0;
    const arm = 11.0;
    final w = size.width;
    final h = size.height;

    // Top-left reticle bracket
    canvas.drawPath(
      Path()
        ..moveTo(pad, pad + arm)
        ..lineTo(pad, pad)
        ..lineTo(pad + arm, pad),
      bracketPaint,
    );
    // Bottom-right reticle bracket
    canvas.drawPath(
      Path()
        ..moveTo(w - pad - arm, h - pad)
        ..lineTo(w - pad, h - pad)
        ..lineTo(w - pad, h - pad - arm),
      bracketPaint,
    );

    // Smartphone outline
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w / 2, h / 2), width: 38, height: 60),
      const Radius.circular(7),
    );
    final phonePaint = Paint()
      ..color = AppColors.darkTextPrimary
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(phoneRect, phonePaint);

    // Speaker slit
    canvas.drawLine(
      Offset(w / 2 - 6, h / 2 - 23),
      Offset(w / 2 + 6, h / 2 - 23),
      Paint()
        ..color = AppColors.darkTextSecondary
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // Animated Safety Orange laser diagnostic scan line across phone glass
    final scanY = (h / 2 - 17) + (scanProgress * 34);
    final scanPaint = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w / 2 - 14, scanY),
      Offset(w / 2 + 14, scanY),
      scanPaint,
    );
  }

  @override
  bool shouldRepaint(_HardwareReticlePainter oldDelegate) =>
      oldDelegate.scanProgress != scanProgress;
}
