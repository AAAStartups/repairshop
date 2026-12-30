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

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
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

    // 1. Logo entrance (0ms -> 420ms)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _inScale = Tween<double>(begin: 0.80, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutBack),
    );
    _inFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );

    // 2. App-open zoom/fade exit (780ms -> 1000ms)
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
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
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    _entranceController.forward();

    // Background warmup while logo animates during launch
    _warmupTimer = Timer(const Duration(milliseconds: 80), () {
      if (!mounted) return;
      ref.read(popularRepairsProvider);
      ref.read(brandsListProvider);
      ref.read(flagshipModelsProvider);
      for (final asset in _topBrandAssets) {
        precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    });

    // Smooth app-open zoom transition starting at 0.78s
    _exitTimer = Timer(const Duration(milliseconds: 780), () {
      if (mounted) _exitController.forward();
    });

    // Navigate to Home at 1.0s
    _launchTimer = Timer(const Duration(milliseconds: 1000), () {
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
      backgroundColor: AppColors.accent,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: AnimatedBuilder(
                  animation:
                      Listenable.merge([_entranceController, _exitController]),
                  builder: (context, child) {
                    final scale =
                        reduceMotion ? 1.0 : _inScale.value * _outScale.value;
                    final opacity = reduceMotion
                        ? 1.0
                        : (_inFade.value * _outFade.value).clamp(0.0, 1.0);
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
                      Semantics(
                          header: true,
                          child: const Text('Fixilex',
                              style: TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -3,
                                  fontSize: 60,
                                  height: 1.1,
                                  color: AppColors.black))),
                      const SizedBox(height: 10),
                      const Text('Phone repair at your door',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black)),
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
