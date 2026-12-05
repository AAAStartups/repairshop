import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';

enum QFBentoTone { standard, elevated, subtle, obsidian, accent }

/// Hardware-studio Bento cell with crisp 1px borders, hover highlight,
/// subtle press physics, optional monospace telemetry header, and WCAG-safe tones.
class QFBentoTile extends StatefulWidget {
  final Widget child;
  final QFBentoTone tone;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final String? tag;
  final Widget? cornerWidget;
  final Color? borderColor;
  final Color? backgroundColor;
  final BoxConstraints? constraints;
  final String? semanticLabel;
  final bool excludeChildSemantics;
  final bool selected;

  const QFBentoTile({
    super.key,
    required this.child,
    this.tone = QFBentoTone.standard,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
    this.onTap,
    this.tag,
    this.cornerWidget,
    this.borderColor,
    this.backgroundColor,
    this.constraints,
    this.semanticLabel,
    this.excludeChildSemantics = false,
    this.selected = false,
  });

  @override
  State<QFBentoTile> createState() => _QFBentoTileState();
}

class _QFBentoTileState extends State<QFBentoTile> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  Color _resolveBackground(BuildContext context) {
    if (widget.backgroundColor != null) return widget.backgroundColor!;
    switch (widget.tone) {
      case QFBentoTone.standard:
        return context.qfCard;
      case QFBentoTone.elevated:
        return context.qfCardElevated;
      case QFBentoTone.subtle:
        return context.qfSurfaceMuted;
      case QFBentoTone.obsidian:
        return context.qfHeroSurface;
      case QFBentoTone.accent:
        return context.qfAccentSurface;
    }
  }

  Color _resolveBorder(BuildContext context) {
    if (widget.borderColor != null && !widget.selected && !_hovered) {
      return widget.borderColor!;
    }
    if (widget.selected || _focused) {
      return AppColors.accent;
    }
    if (_hovered && widget.onTap != null) {
      return AppColors.accent.withValues(alpha: 0.72);
    }
    if (widget.borderColor != null) return widget.borderColor!;
    switch (widget.tone) {
      case QFBentoTone.obsidian:
        return context.qfHeroBorder;
      case QFBentoTone.accent:
        return context.qfAccentBorder;
      default:
        return context.qfBorder;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isInteractive = widget.onTap != null;
    final isObsidian = widget.tone == QFBentoTone.obsidian;

    final bg = _resolveBackground(context);
    final border = _resolveBorder(context);
    final borderWidth = (widget.selected || _focused) ? 1.6 : 1.0;

    final Widget body = (widget.tag == null && widget.cornerWidget == null)
        ? widget.child
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (widget.tag != null)
                    Expanded(
                      child: Text(
                        widget.tag!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          dark: isObsidian || isDark,
                          color: isObsidian
                              ? AppColors.darkTextSecondary
                              : context.qfTextSecondary,
                          size: 10,
                          letterSpacing: 0.85,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (widget.cornerWidget != null) widget.cornerWidget!,
                ],
              ),
              const SizedBox(height: 10),
              widget.child,
            ],
          );

    Widget surface = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      constraints: widget.constraints,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: border, width: borderWidth),
        boxShadow: (_hovered && isInteractive && !isDark)
            ? [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: isInteractive
            ? InkWell(
                onTap: widget.onTap,
                onTapDown: (_) {
                  HapticFeedback.selectionClick();
                  if (!reduceMotion && mounted) setState(() => _pressed = true);
                },
                onTapUp: (_) {
                  if (mounted && _pressed) setState(() => _pressed = false);
                },
                onTapCancel: () {
                  if (mounted && _pressed) setState(() => _pressed = false);
                },
                borderRadius: BorderRadius.circular(widget.borderRadius),
                splashColor: AppColors.accent.withValues(alpha: 0.08),
                highlightColor: Colors.transparent,
                child: Padding(padding: widget.padding, child: body),
              )
            : Padding(padding: widget.padding, child: body),
      ),
    );

    if (!reduceMotion && isInteractive) {
      surface = AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: surface,
      );
    }

    if (isInteractive) {
      surface = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (e) {
          if (e.kind != PointerDeviceKind.mouse) return;
          if (mounted && !_hovered) setState(() => _hovered = true);
        },
        onExit: (e) {
          if (e.kind != PointerDeviceKind.mouse) return;
          if (mounted && _hovered) setState(() => _hovered = false);
        },
        child: FocusableActionDetector(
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
          onShowFocusHighlight: (f) {
            if (mounted && _focused != f) setState(() => _focused = f);
          },
          child: surface,
        ),
      );
    }

    if (widget.excludeChildSemantics) {
      surface = ExcludeSemantics(child: surface);
    }

    if (!isInteractive && widget.semanticLabel == null) return surface;

    return Semantics(
      button: isInteractive,
      enabled: isInteractive,
      selected: widget.selected ? true : null,
      label: widget.semanticLabel,
      child: widget.excludeChildSemantics ? surface : MergeSemantics(child: surface),
    );
  }
}

/// Adaptive Bento Grid that calculates symmetric multi-column card widths cleanly
/// from LayoutBuilder constraints (no stretched rows or ragged trailing widths).
class QFBentoGrid extends StatelessWidget {
  final List<Widget> children;
  final int desktopColumns;
  final int tabletColumns;
  final int mobileColumns;
  final double spacing;

  const QFBentoGrid({
    super.key,
    required this.children,
    this.desktopColumns = 3,
    this.tabletColumns = 2,
    this.mobileColumns = 1,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 920
            ? desktopColumns
            : (w >= 620 ? tabletColumns : mobileColumns);
        final safeCols = cols < 1 ? 1 : cols;
        final itemWidth = (w - (spacing * (safeCols - 1))) / safeCols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: children
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(),
        );
      },
    );
  }
}
