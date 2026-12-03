import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Unified responsive scroll physics across Web, iOS, and Android.
ScrollPhysics get qfScrollPhysics =>
    const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

/// Constrains page content width on wide viewports (tablets/desktop web)
/// while keeping full edge-to-edge behavior on phones.
class QFResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const QFResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 840,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: padding != null
            ? Padding(padding: padding!, child: child)
            : child,
      ),
    );
  }
}

/// Shared sticky bottom action bar used across multi-step booking flows,
/// respecting dark mode, keyboard focus traversal, and max-width on desktop.
class QFFlowBottomBar extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const QFFlowBottomBar({
    super.key,
    required this.child,
    this.maxWidth = 840,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: context.qfDivider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.qfIsDark ? 0.25 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: FocusTraversalGroup(
          child: QFResponsiveContainer(
            maxWidth: maxWidth,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: child,
          ),
        ),
      ),
    );
  }
}
