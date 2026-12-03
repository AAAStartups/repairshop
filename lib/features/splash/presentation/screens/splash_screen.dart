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
  late final AnimationController _exitController;
  late final Animation<double> _inScale;
  late final Animation<double> _inFade;
  late final Animation<double> _outScale;
  late final Animation<double> _outFade;

  Timer? _exitTimer;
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

    // 1. Logo entrance (0ms -> 600ms)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _inScale = Tween<double>(begin: 0.80, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutBack),
    );
    _inFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );

    // 2. App-open zoom/fade exit (1680ms -> 2000ms)
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _outScale = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeInCubic),
    );
    _outFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeIn),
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

    // Background warmup while logo animates for 2 seconds
    _warmupTimer = Timer(const Duration(milliseconds: 80), () {
      if (!mounted) return;
      ref.read(popularRepairsProvider);
      ref.read(brandsListProvider);
      ref.read(flagshipModelsProvider);
      for (final asset in _topBrandAssets) {
        precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    });

    // Smooth app-open zoom transition starting at 1.68s
    _exitTimer = Timer(const Duration(milliseconds: 1680), () {
      if (mounted) _exitController.forward();
    });

    // Navigate to Home at 2.0s
    _launchTimer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _launchTimer?.cancel();
    _warmupTimer?.cancel();
    _entranceController.dispose();
    _exitController.dispose();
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
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.14),
                      radius: 0.85,
                      colors: [
                        AppColors.accent.withValues(alpha: 0.13),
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
                  animation: Listenable.merge([_entranceController, _exitController]),
                  builder: (context, child) {
                    final scale = reduceMotion ? 1.0 : _inScale.value * _outScale.value;
                    final opacity = reduceMotion ? 1.0 : (_inFade.value * _outFade.value).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: opacity,
                      child: Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.18),
                              blurRadius: 42,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const KaptonLogoMark(size: 116),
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
          ],
        ),
      ),
    );
  }
}
