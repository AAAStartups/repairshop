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
  late final AnimationController _logoController;
  late final AnimationController _textController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kIsWeb ? 180 : 650),
    );
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kIsWeb ? 150 : 500),
    );

    _logoScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutCubic),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeIn),
    );

    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    _startAnimations();
  }

  Future<void> _startAnimations() async {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    // Pre-fetch catalog while splash shows (uses cached responses immediately when warm)
    ref.read(popularRepairsProvider);
    ref.read(brandsListProvider);
    ref.read(flagshipModelsProvider);

    if (kIsWeb) {
      _logoController.forward();
      _textController.forward();
      await Future.delayed(const Duration(milliseconds: 180));
      if (mounted) context.go('/home');
      return;
    }

    await Future.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    _logoController.forward();

    await Future.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    _textController.forward();

    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) {
      context.go('/home');
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: SafeArea(
        child: SizedBox.expand(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedBuilder(
                  animation: _logoController,
                  builder: (context, child) => Transform.scale(
                    scale: _logoScale.value,
                    child: Opacity(opacity: _logoOpacity.value, child: child),
                  ),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: AppColors.darkCard,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.darkBorder, width: 1),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 12,
                          right: 12,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const Center(
                          child: Text(
                            'QF',
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkTextPrimary,
                              letterSpacing: -1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedBuilder(
                  animation: _textController,
                  builder: (context, child) => SlideTransition(
                    position: _textSlide,
                    child: Opacity(opacity: _textOpacity.value, child: child),
                  ),
                  child: Column(
                    children: [
                      Semantics(
                        header: true,
                        child: RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkTextPrimary,
                              letterSpacing: -1.0,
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
                        'HARDWARE LAB • 30-MIN DISPATCH',
                        style: TextStyle(
                          fontFamily: 'SpaceMono',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkTextSecondary,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: _textController,
          builder: (context, child) => Opacity(opacity: _textOpacity.value, child: child),
          child: const Padding(
            padding: EdgeInsets.only(bottom: 28),
            child: Text(
              'OEM CERTIFIED • 180-DAY WARRANTY',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'SpaceMono',
                fontSize: 10.5,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.9,
                color: AppColors.darkTextSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
