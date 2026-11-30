import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../theme/theme_controller.dart';

class AppThemeScope extends ConsumerWidget {
  const AppThemeScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final brightness = switch (mode) {
      AppThemeMode.light => Brightness.light,
      AppThemeMode.dark => Brightness.dark,
      AppThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = brightness == Brightness.dark
        ? AppTheme.dark
        : AppTheme.light;
    return Theme(data: theme, child: child);
  }
}
