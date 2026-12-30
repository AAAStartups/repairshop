import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';

class QFPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final Duration duration;
  final String? semanticLabel;
  final bool? selected;
  final bool? checked;
  final bool excludeChildSemantics;
  final bool enforceMinTapTarget;
  final double focusBorderRadius;

  const QFPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.duration = const Duration(milliseconds: 105),
    this.semanticLabel,
    this.selected,
    this.checked,
    this.excludeChildSemantics = false,
    this.enforceMinTapTarget = true,
    this.focusBorderRadius = 16,
  });

  @override
  State<QFPressable> createState() => _QFPressableState();
}

class _QFPressableState extends State<QFPressable>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: const Duration(milliseconds: 165),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: widget.pressedScale,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap != null && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward();
    }
  }

  void _activate() {
    if (widget.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.onTap!();
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap != null && !MediaQuery.disableAnimationsOf(context)) {
      _controller.reverse();
    }
  }

  void _onTapCancel() {
    if (widget.onTap != null && !MediaQuery.disableAnimationsOf(context)) {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.onTap != null;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final focusColor = isDark ? AppColors.accent : AppColors.primary;

    Widget interactive = ConstrainedBox(
      constraints: widget.enforceMinTapTarget
          ? const BoxConstraints(minWidth: 48, minHeight: 48)
          : const BoxConstraints(),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.focusBorderRadius),
          border: _isFocused ? Border.all(color: focusColor, width: 2) : null,
        ),
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: isEnabled ? _activate : null,
          behavior: HitTestBehavior.opaque,
          child: reduceMotion
              ? widget.child
              : AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) => Transform.scale(
                    scale: _scaleAnimation.value,
                    child: child,
                  ),
                  child: widget.child,
                ),
        ),
      ),
    );

    if (widget.excludeChildSemantics) {
      interactive = ExcludeSemantics(child: interactive);
    }

    return Semantics(
      button: isEnabled,
      enabled: isEnabled,
      selected: widget.selected,
      checked: widget.checked,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: isEnabled,
        mouseCursor:
            isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (mounted && _isFocused != focused) {
            setState(() => _isFocused = focused);
          }
        },
        child: interactive,
      ),
    );
  }
}
