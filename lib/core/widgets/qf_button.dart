import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Button visual variants for the QuickFix design system.
enum QFButtonVariant {
  primary,
  accent,
  secondary,
  glass,
  outlined,
  ghost,
}

/// High-contrast, keyboard-accessible, theme-adaptive button component.
class QFButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final QFButtonVariant variant;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final Widget? customLeading;
  final Widget? customTrailing;
  final double? width;
  final double height;
  final double borderRadius;
  final double? fontSize;
  final FontWeight? fontWeight;
  final bool showShimmer;
  final bool showPulse;
  final bool enableHaptic;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;
  final double? elevation;
  final String? semanticLabel;

  const QFButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.variant = QFButtonVariant.primary,
    this.prefixIcon,
    this.suffixIcon,
    this.customLeading,
    this.customTrailing,
    this.width,
    this.height = 54,
    this.borderRadius = 16,
    this.fontSize,
    this.fontWeight,
    this.showShimmer = false,
    this.showPulse = false,
    this.enableHaptic = true,
    this.gradient,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.boxShadow,
    this.elevation,
    this.semanticLabel,
  });

  factory QFButton.shimmer({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    QFButtonVariant variant = QFButtonVariant.primary,
    IconData? prefixIcon,
    IconData? suffixIcon,
    Widget? customLeading,
    Widget? customTrailing,
    double? width,
    double height = 54,
    double borderRadius = 16,
  }) {
    return QFButton(
      key: key,
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      variant: variant,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      customLeading: customLeading,
      customTrailing: customTrailing,
      width: width,
      height: height,
      borderRadius: borderRadius,
      showShimmer: true,
    );
  }

  factory QFButton.pulse({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    QFButtonVariant variant = QFButtonVariant.accent,
    IconData? prefixIcon,
    IconData? suffixIcon,
    Widget? customLeading,
    Widget? customTrailing,
    double? width,
    double height = 54,
    double borderRadius = 16,
  }) {
    return QFButton(
      key: key,
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      variant: variant,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      customLeading: customLeading,
      customTrailing: customTrailing,
      width: width,
      height: height,
      borderRadius: borderRadius,
      showPulse: true,
    );
  }

  factory QFButton.glass({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    IconData? prefixIcon,
    IconData? suffixIcon,
    Widget? customLeading,
    Widget? customTrailing,
    double? width,
    double height = 54,
    double borderRadius = 16,
    Color? textColor,
  }) {
    return QFButton(
      key: key,
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      variant: QFButtonVariant.glass,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      customLeading: customLeading,
      customTrailing: customTrailing,
      width: width,
      height: height,
      borderRadius: borderRadius,
      textColor: textColor,
    );
  }

  @override
  State<QFButton> createState() => _QFButtonState();
}

class _QFButtonState extends State<QFButton> with TickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnimation;

  AnimationController? _shimmerController;
  AnimationController? _pulseController;
  Animation<double>? _pulseAnimation;

  bool _isHovered = false;
  bool _isFocused = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.965).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAmbientControllers();
  }

  void _syncAmbientControllers() {
    if (_reduceMotion) {
      _shimmerController?.stop();
      _pulseController?.stop();
      return;
    }
    if (widget.showShimmer && _shimmerController == null) {
      _shimmerController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2600),
      )..repeat();
    } else if (widget.showShimmer && !(_shimmerController?.isAnimating ?? false)) {
      _shimmerController?.repeat();
    }

    if (widget.showPulse && _pulseController == null) {
      _pulseController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      );
      _pulseAnimation = CurvedAnimation(
        parent: _pulseController!,
        curve: Curves.easeInOut,
      );
      _pulseController!.repeat(reverse: true);
    } else if (widget.showPulse && !(_pulseController?.isAnimating ?? false)) {
      _pulseController?.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant QFButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showShimmer != oldWidget.showShimmer) {
      if (!widget.showShimmer) {
        _shimmerController?.dispose();
        _shimmerController = null;
      } else {
        _syncAmbientControllers();
      }
    }
    if (widget.showPulse != oldWidget.showPulse) {
      if (!widget.showPulse) {
        _pulseController?.dispose();
        _pulseController = null;
        _pulseAnimation = null;
      } else {
        _syncAmbientControllers();
      }
    }
  }

  @override
  void dispose() {
    _pressController.dispose();
    _shimmerController?.dispose();
    _pulseController?.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onPressed == null || widget.isLoading) return;
    if (widget.enableHaptic) {
      HapticFeedback.lightImpact();
    }
    if (!_reduceMotion) {
      _pressController.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onPressed == null || widget.isLoading) return;
    if (!_reduceMotion) {
      _pressController.reverse();
    }
  }

  void _onTapCancel() {
    if (widget.onPressed == null || widget.isLoading) return;
    if (!_reduceMotion) {
      _pressController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.onPressed == null || widget.isLoading;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color fgColor;
    Color? bgColor = widget.backgroundColor;
    Gradient? bgGradient = widget.gradient;
    Color? borderColor = widget.borderColor;
    Color glowColor;

    switch (widget.variant) {
      case QFButtonVariant.primary:
        bgGradient ??= const LinearGradient(
          colors: [Color(0xFF003A26), Color(0xFF005A3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        fgColor = widget.textColor ?? Colors.white;
        glowColor = const Color(0xFF003A26);
        break;
      case QFButtonVariant.accent:
        bgGradient ??= const LinearGradient(
          colors: [Color(0xFFEDB000), Color(0xFFFFC72C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
        fgColor = widget.textColor ?? const Color(0xFF003A26);
        glowColor = const Color(0xFFEDB000);
        break;
      case QFButtonVariant.secondary:
        bgColor ??= isDark ? const Color(0xFF1F2D27) : const Color(0xFFF1F6F3);
        fgColor = widget.textColor ?? (isDark ? Colors.white : const Color(0xFF003A26));
        borderColor ??= isDark
            ? const Color(0xFF384942)
            : const Color(0xFF7A8A83);
        glowColor = const Color(0xFF003A26).withValues(alpha: 0.15);
        break;
      case QFButtonVariant.glass:
        bgColor ??= isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.72);
        fgColor = widget.textColor ?? (isDark ? Colors.white : const Color(0xFF003A26));
        borderColor ??= isDark
            ? Colors.white.withValues(alpha: 0.25)
            : const Color(0xFF7A8A83);
        glowColor = Colors.white.withValues(alpha: 0.2);
        break;
      case QFButtonVariant.outlined:
        bgColor ??= Colors.transparent;
        fgColor = widget.textColor ?? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF003A26));
        borderColor ??= fgColor;
        glowColor = fgColor.withValues(alpha: 0.15);
        break;
      case QFButtonVariant.ghost:
        bgColor ??= Colors.transparent;
        fgColor = widget.textColor ?? (isDark ? Colors.white : const Color(0xFF003A26));
        glowColor = Colors.transparent;
        break;
    }

    final effectiveRadius = widget.borderRadius;
    final focusOutlineColor = isDark ? const Color(0xFFEDB000) : const Color(0xFF003A26);
    final effectiveLabel = widget.semanticLabel ??
        (widget.isLoading ? '${widget.label}, loading' : widget.label);

    return Semantics(
      button: true,
      enabled: !isDisabled,
      label: effectiveLabel,
      child: FocusableActionDetector(
        enabled: !isDisabled,
        mouseCursor: isDisabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (!isDisabled) widget.onPressed?.call();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (v) {
          if (mounted && _isFocused != v) setState(() => _isFocused = v);
        },
        onShowHoverHighlight: (v) {
          if (mounted && _isHovered != v) setState(() => _isHovered = v);
        },
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: isDisabled ? null : widget.onPressed,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _pressController,
              if (_pulseAnimation != null) _pulseAnimation!,
            ]),
            builder: (context, child) {
              final scale = _reduceMotion ? 1.0 : _scaleAnimation.value;
              final pulseVal = _reduceMotion ? 0.0 : (_pulseAnimation?.value ?? 0.0);

              List<BoxShadow> shadows = [];
              if (!isDisabled && widget.boxShadow != null) {
                shadows = widget.boxShadow!;
              } else if (!isDisabled && widget.variant != QFButtonVariant.ghost) {
                if (widget.variant == QFButtonVariant.primary) {
                  shadows = [
                    BoxShadow(
                      color: glowColor.withValues(alpha: (0.28 + (widget.showPulse ? pulseVal * 0.12 : 0.0)) * scale),
                      blurRadius: 16.0 * scale + (widget.showPulse ? pulseVal * 8.0 : 0.0),
                      offset: Offset(0, 7.0 * scale),
                      spreadRadius: -2.0 + (widget.showPulse ? pulseVal * 2.5 : 0.0),
                    ),
                  ];
                } else if (widget.variant == QFButtonVariant.accent) {
                  shadows = [
                    BoxShadow(
                      color: glowColor.withValues(alpha: (0.38 + (widget.showPulse ? pulseVal * 0.14 : 0.0)) * scale),
                      blurRadius: 18.0 * scale + (widget.showPulse ? pulseVal * 10.0 : 0.0),
                      offset: Offset(0, 8.0 * scale),
                      spreadRadius: -1.0 + (widget.showPulse ? pulseVal * 3.0 : 0.0),
                    ),
                  ];
                }
              }

              return Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: isDisabled ? 0.55 : (_isHovered ? 0.94 : 1.0),
                  child: Container(
                    width: widget.width ?? double.infinity,
                    constraints: BoxConstraints(
                      minHeight: widget.height.clamp(48.0, 200.0),
                      minWidth: 48.0,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(effectiveRadius),
                      boxShadow: shadows,
                      border: _isFocused ? Border.all(color: focusOutlineColor, width: 2.5) : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(effectiveRadius),
                      child: _buildButtonBody(
                        context: context,
                        bgColor: bgColor,
                        bgGradient: bgGradient,
                        borderColor: borderColor,
                        fgColor: fgColor,
                        effectiveRadius: effectiveRadius,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildButtonBody({
    required BuildContext context,
    required Color? bgColor,
    required Gradient? bgGradient,
    required Color? borderColor,
    required Color fgColor,
    required double effectiveRadius,
  }) {
    final isGlass = widget.variant == QFButtonVariant.glass;

    Widget content = Container(
      constraints: BoxConstraints(minHeight: widget.height.clamp(48.0, 200.0)),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bgGradient == null ? bgColor : null,
        gradient: bgGradient,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: borderColor != null
            ? Border.all(
                color: borderColor,
                width: widget.variant == QFButtonVariant.outlined ? 1.5 : 1.2,
              )
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.showShimmer &&
              _shimmerController != null &&
              widget.onPressed != null &&
              !_reduceMotion)
            Positioned.fill(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _shimmerController!,
                  builder: (context, _) {
                    final progress = _shimmerController!.value;
                    final sweepRatio = (progress / 0.6).clamp(0.0, 1.0);
                    if (progress > 0.6) return const SizedBox.shrink();

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final translateX = -width + (2 * width * sweepRatio);
                        return Transform.translate(
                          offset: Offset(translateX, 0),
                          child: Transform.rotate(
                            angle: 0.35,
                            child: Container(
                              width: width * 0.35,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.0),
                                    Colors.white.withValues(
                                      alpha: widget.variant == QFButtonVariant.accent ? 0.35 : 0.22,
                                    ),
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),

          Center(
            child: widget.isLoading
                ? Semantics(
                    label: 'Loading',
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(fgColor),
                      ),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.customLeading != null) ...[
                        ExcludeSemantics(child: widget.customLeading!),
                        const SizedBox(width: 8),
                      ] else if (widget.prefixIcon != null) ...[
                        ExcludeSemantics(
                          child: Icon(widget.prefixIcon, color: fgColor, size: 20),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: widget.fontSize ?? 15.5,
                            fontWeight: widget.fontWeight ?? FontWeight.w700,
                            color: fgColor,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                      if (widget.customTrailing != null) ...[
                        const SizedBox(width: 8),
                        ExcludeSemantics(child: widget.customTrailing!),
                      ] else if (widget.suffixIcon != null) ...[
                        const SizedBox(width: 8),
                        ExcludeSemantics(
                          child: Icon(widget.suffixIcon, color: fgColor, size: 20),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );

    if (isGlass && !kIsWeb) {
      return RepaintBoundary(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: content,
        ),
      );
    }
    return content;
  }
}
