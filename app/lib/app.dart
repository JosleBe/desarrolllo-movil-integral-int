import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/ambiente.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_runtime.dart';
import 'core/theme/theme_providers.dart';

class SruuApp extends ConsumerWidget {
  const SruuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'SRUU',
      debugShowCheckedModeBanner: Ambiente.mostrarBanner,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) =>
          AppRuntime(child: child ?? const SizedBox.shrink()),
    );
  }
}
