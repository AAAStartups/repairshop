import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_colors.dart';

class QFAppBar extends StatelessWidget implements PreferredSizeWidget {
  static DateTime? _lastBackTap;

  final String? title;
  final String? subtitle;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final bool showBack;
  final VoidCallback? onBack;
  final Color? backgroundColor;
  final bool transparent;

  const QFAppBar({
    super.key,
    this.title,
    this.subtitle,
    this.titleWidget,
    this.actions,
    this.showBack = true,
    this.onBack,
    this.backgroundColor,
    this.transparent = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final bg = transparent
        ? Colors.transparent
        : backgroundColor ?? context.qfSurface;
    final backTooltip = MaterialLocalizations.of(context).backButtonTooltip;

    return AppBar(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      bottom: transparent
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: context.qfDivider),
            ),
      leadingWidth: showBack ? 64 : null,
      leading: showBack
          ? Center(
              child: IconButton(
                tooltip: backTooltip,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onBack ??
                    () {
                      final now = DateTime.now();
                      if (_lastBackTap != null &&
                          now.difference(_lastBackTap!).inMilliseconds < 380) {
                        return;
                      }
                      _lastBackTap = now;
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 15,
                    color: context.qfTextPrimary,
                  ),
                ),
              ),
            )
          : null,
      automaticallyImplyLeading: false,
      title: titleWidget ??
          (title != null
              ? Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.qfTextPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'SpaceMono',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.2,
                            color: context.qfTextSecondary,
                          ),
                        ),
                    ],
                  ),
                )
              : null),
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 4);
}
