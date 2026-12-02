import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_colors.dart';

class QFAppBar extends StatelessWidget implements PreferredSizeWidget {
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
      leadingWidth: showBack ? 64 : null,
      leading: showBack
          ? Center(
              child: IconButton(
                tooltip: backTooltip,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onBack ??
                    () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                icon: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 16,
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
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.qfTextPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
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
