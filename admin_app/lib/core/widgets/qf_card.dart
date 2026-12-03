import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';

class QFCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double elevation;
  final Gradient? gradient;
  final bool enableSpring;
  final String? semanticLabel;

  const QFCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 16,
    this.backgroundColor,
    this.borderColor,
    this.onTap,
    this.elevation = 0,
    this.gradient,
    this.enableSpring = true,
    this.semanticLabel,
  });

  @override
  State<QFCard> createState() => _QFCardState();
}

class _QFCardState extends State<QFCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap != null && widget.enableSpring && !MediaQuery.disableAnimationsOf(context)) {
      HapticFeedback.selectionClick();
      _pressController.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap != null && widget.enableSpring && !MediaQuery.disableAnimationsOf(context)) {
      _pressController.reverse();
    }
  }

  void _onTapCancel() {
    if (widget.onTap != null && widget.enableSpring && !MediaQuery.disableAnimationsOf(context)) {
      _pressController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.backgroundColor ?? context.qfCard;
    final border = widget.borderColor ?? context.qfBorder;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final cardContent = Container(
      padding: widget.padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.gradient == null ? bg : null,
        gradient: widget.gradient,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: border, width: 1),
      ),
      child: widget.child,
    );

    final interactive = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(widget.borderRadius),
      elevation: widget.elevation,
      child: widget.onTap != null
          ? InkWell(
              onTap: widget.onTap,
              onTapDown: _onTapDown,
              onTapUp: _onTapUp,
              onTapCancel: _onTapCancel,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              splashColor: context.qfBrandHighlight.withValues(alpha: 0.08),
              highlightColor: Colors.transparent,
              child: cardContent,
            )
          : cardContent,
    );

    final animated = reduceMotion
        ? interactive
        : AnimatedBuilder(
            animation: _pressController,
            builder: (context, child) => Transform.scale(
              scale: widget.onTap != null && widget.enableSpring ? _scaleAnimation.value : 1.0,
              child: child,
            ),
            child: interactive,
          );

    if (widget.onTap == null) return animated;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: MergeSemantics(child: animated),
    );
  }
}
