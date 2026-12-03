import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class QFAnimatedPulse extends StatefulWidget {
  final double size;
  final double glowRadius;
  final Color color;
  final int ringCount;
  final Duration duration;
  final Curve curve;
  final bool isActive;
  final bool showCoreGlow;
  final Widget? child;

  const QFAnimatedPulse({
    super.key,
    this.size = 10.0,
    this.glowRadius = 24.0,
    this.color = AppColors.successTextLight,
    this.ringCount = 2,
    this.duration = const Duration(milliseconds: 1800),
    this.curve = Curves.easeOutCubic,
    this.isActive = true,
    this.showCoreGlow = true,
    this.child,
  });

  factory QFAnimatedPulse.live({
    Key? key,
    double size = 10.0,
    double glowRadius = 22.0,
    bool isActive = true,
  }) {
    return QFAnimatedPulse(
      key: key,
      size: size,
      glowRadius: glowRadius,
      color: AppColors.success,
      isActive: isActive,
    );
  }

  factory QFAnimatedPulse.warning({
    Key? key,
    double size = 10.0,
    double glowRadius = 22.0,
    bool isActive = true,
  }) {
    return QFAnimatedPulse(
      key: key,
      size: size,
      glowRadius: glowRadius,
      color: AppColors.accent,
      isActive: isActive,
    );
  }

  factory QFAnimatedPulse.primary({
    Key? key,
    double size = 10.0,
    double glowRadius = 22.0,
    bool isActive = true,
  }) {
    return QFAnimatedPulse(
      key: key,
      size: size,
      glowRadius: glowRadius,
      color: AppColors.primaryLight,
      isActive: isActive,
    );
  }

  @override
  State<QFAnimatedPulse> createState() => _QFAnimatedPulseState();
}

class _QFAnimatedPulseState extends State<QFAnimatedPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.isActive && !_reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void didUpdateWidget(covariant QFAnimatedPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }
    if (widget.isActive != oldWidget.isActive) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double boxSize = (widget.glowRadius * 2).clamp(widget.size, 200.0);

    return ExcludeSemantics(
      child: SizedBox(
        width: boxSize,
        height: boxSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.isActive && !_reduceMotion)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    return CustomPaint(
                      size: Size(boxSize, boxSize),
                      painter: _PulseRingsPainter(
                        progress: _controller.value,
                        color: widget.color,
                        ringCount: widget.ringCount,
                        coreRadius: widget.size / 2,
                      maxRadius: widget.glowRadius,
                      curve: widget.curve,
                    ),
                  );
                },
              ),
            ),
            if (widget.child != null)
              widget.child!
            else
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                  boxShadow: widget.showCoreGlow
                      ? [
                          BoxShadow(
                            color: widget.color.withValues(alpha: 0.45),
                            blurRadius: widget.size * 0.8,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PulseRingsPainter extends CustomPainter {
  final double progress;
  final Color color;
  final int ringCount;
  final double coreRadius;
  final double maxRadius;
  final Curve curve;

  _PulseRingsPainter({
    required this.progress,
    required this.color,
    required this.ringCount,
    required this.coreRadius,
    required this.maxRadius,
    required this.curve,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final totalDistance = maxRadius - coreRadius;

    for (int i = 0; i < ringCount; i++) {
      final ringOffset = (progress + (i / ringCount)) % 1.0;
      final curvedProgress = curve.transform(ringOffset);
      final currentRadius = coreRadius + (totalDistance * curvedProgress);
      final alpha = (1.0 - curvedProgress).clamp(0.0, 1.0) * 0.45;

      canvas.drawCircle(
        center,
        currentRadius,
        Paint()
          ..color = color.withValues(alpha: alpha * 0.4)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        currentRadius,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PulseRingsPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.ringCount != ringCount ||
        oldDelegate.coreRadius != coreRadius ||
        oldDelegate.maxRadius != maxRadius;
  }
}

class QFAnimatedPulseBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color? backgroundColor;
  final Color? textColor;
  final double dotSize;
  final double glowRadius;
  final TextStyle? textStyle;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  const QFAnimatedPulseBadge({
    super.key,
    required this.label,
    this.color = AppColors.successTextLight,
    this.backgroundColor,
    this.textColor,
    this.dotSize = 8.0,
    this.glowRadius = 14.0,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.borderRadius,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final effectiveColor = color;
    final effectiveBg = backgroundColor ?? effectiveColor.withValues(alpha: 0.12);
    final effectiveText = textColor ?? (isDark ? AppColors.successTextDark : effectiveColor);
    final radius = borderRadius ?? BorderRadius.circular(999);

    final badgeChild = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: radius,
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          QFAnimatedPulse(
            size: dotSize,
            glowRadius: glowRadius,
            color: effectiveText,
            showCoreGlow: true,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyle ??
                  TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: effectiveText,
                    letterSpacing: 0.4,
                  ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(label: label, child: badgeChild);
    }

    return Semantics(
      button: true,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: badgeChild,
            ),
          ),
        ),
      ),
    );
  }
}
