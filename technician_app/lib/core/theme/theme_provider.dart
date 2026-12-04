import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.system);

  void toggleTheme() {
    final platformDark =
        SchedulerBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    final currentlyDark =
        state == ThemeMode.dark || (state == ThemeMode.system && platformDark);
    state = currentlyDark ? ThemeMode.light : ThemeMode.dark;
  }

  void setTheme(ThemeMode mode) {
    state = mode;
  }

  bool get isDark {
    final platformDark =
        SchedulerBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    return state == ThemeMode.dark || (state == ThemeMode.system && platformDark);
  }
}
