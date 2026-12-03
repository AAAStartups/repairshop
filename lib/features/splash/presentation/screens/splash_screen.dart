import 'dart:async';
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
  late final AnimationController _scanController;
  late final AnimationController _progressController;

  Timer? _launchTimer;
  Timer? _warmupTimer;

  static const _topBrandAssets = [
    'assets/brands/apple.png',
    'assets/brands/samsung.png',
    'assets/brands/oneplus.png',
    'assets/brands/xiaomi.png',
    'assets/brands/redmi.png',
    'assets/brands/vivo.png',
    'assets/brands/realme.png',
    'assets/brands/oppo.png',
  ];

  @override
  void initState() {
    super.initState();

    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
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

    _progressController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _scanController.repeat(reverse: true);
      }
    });

    // Defer API & PNG texture decoding slightly after Frame 1 so the scan beam stays 60fps
    _warmupTimer = Timer(const Duration(milliseconds: 60), () {
      if (!mounted) return;
      ref.read(popularRepairsProvider);
      ref.read(brandsListProvider);
      ref.read(flagshipModelsProvider);
      for (final asset in _topBrandAssets) {
        precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    });

    _launchTimer = Timer(const Duration(milliseconds: 780), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    _warmupTimer?.cancel();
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
                        AppColors.accent.withValues(alpha: 0.08),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PrecisionHardwareEmblem(
                      scanAnimation: reduceMotion
                          ? kAlwaysDismissedAnimation
                          : _scanController,
                    ),
                    const SizedBox(height: 28),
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
              RepaintBoundary(
                child: ConstrainedBox(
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
          // Static hardware chassis + phone frame (painted once & cached cleanly on GPU)
          const RepaintBoundary(
            child: CustomPaint(
              size: Size(118, 118),
              painter: _StaticHardwareChassisPainter(),
            ),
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
          // Lightweight hardware-composited scan line (no CustomPaint redraw per frame)
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: scanAnimation,
              builder: (_, child) {
                final offsetY = -16.0 + (scanAnimation.value * 32.0);
                return Transform.translate(
                  offset: Offset(0, offsetY),
                  child: child,
                );
              },
              child: Container(
                width: 28,
                height: 2.8,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaticHardwareChassisPainter extends CustomPainter {
  const _StaticHardwareChassisPainter();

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

    canvas.drawPath(
      Path()
        ..moveTo(pad, pad + arm)
        ..lineTo(pad, pad)
        ..lineTo(pad + arm, pad),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w - pad - arm, h - pad)
        ..lineTo(w - pad, h - pad)
        ..lineTo(w - pad, h - pad - arm),
      bracketPaint,
    );

    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w / 2, h / 2), width: 38, height: 60),
      const Radius.circular(7),
    );
    final phonePaint = Paint()
      ..color = AppColors.darkTextPrimary
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(phoneRect, phonePaint);

    canvas.drawLine(
      Offset(w / 2 - 6, h / 2 - 23),
      Offset(w / 2 + 6, h / 2 - 23),
      Paint()
        ..color = AppColors.darkTextSecondary
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StaticHardwareChassisPainter oldDelegate) => false;
}
