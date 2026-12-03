import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/kapton_logo.dart';
import '../../../catalog/data/catalog_repository.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _progressController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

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

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _scaleAnim = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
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

    _entranceController.forward();
    _progressController.forward();

    // Defer API & PNG texture decoding slightly after Frame 1 so animation stays 60fps
    _warmupTimer = Timer(const Duration(milliseconds: 60), () {
      if (!mounted) return;
      ref.read(popularRepairsProvider);
      ref.read(brandsListProvider);
      ref.read(flagshipModelsProvider);
      for (final asset in _topBrandAssets) {
        precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    });

    _launchTimer = Timer(const Duration(milliseconds: 820), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    _warmupTimer?.cancel();
    _entranceController.dispose();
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
            // Precision Studio Radial Glow
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.16),
                      radius: 0.85,
                      colors: [
                        AppColors.accent.withValues(alpha: 0.11),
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
                child: FadeTransition(
                  opacity: reduceMotion ? kAlwaysCompleteAnimation : _fadeAnim,
                  child: ScaleTransition(
                    scale: reduceMotion ? kAlwaysCompleteAnimation : _scaleAnim,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.accent.withValues(alpha: 0.14),
                                blurRadius: 36,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const KaptonLogoMark(size: 112),
                        ),
                        const SizedBox(height: 26),
                        Semantics(
                          header: true,
                          child: const KaptonWordmark(fontSize: 40, dark: true),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Precision Doorstep Device Care',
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
