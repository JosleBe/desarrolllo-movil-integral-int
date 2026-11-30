import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode {
  system('Según el sistema'),
  light('Claro'),
  dark('Oscuro');

  const AppThemeMode(this.label);

  final String label;

  String get shortLabel => switch (this) {
    AppThemeMode.system => 'Sistema',
    AppThemeMode.light => 'Claro',
    AppThemeMode.dark => 'Oscuro',
  };
}

final themeModeControllerProvider =
    NotifierProvider<ThemeModeController, AppThemeMode>(
      ThemeModeController.new,
    );

final themeModeProvider = themeModeControllerProvider;

final setThemeModeProvider = Provider<ThemeModeSetter>(ThemeModeSetter.new);

class ThemeModeController extends Notifier<AppThemeMode> {
  static const storageKey = 'sruu_theme_mode';

  Future<void>? _restoreFuture;

  @override
  AppThemeMode build() {
    unawaitedRestore();
    return AppThemeMode.system;
  }

  Future<void> unawaitedRestore() => _restoreFuture ??= _restore();

  Future<void> ready() => unawaitedRestore();

  Future<void> set(AppThemeMode mode) async {
    state = mode;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(storageKey, mode.name);
    } on Object {
      return;
    }
  }

  Future<void> _restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(storageKey);
      if (stored == null) return;
      for (final mode in AppThemeMode.values) {
        if (mode.name == stored) {
          state = mode;
          return;
        }
      }
    } on Object {
      return;
    }
  }
}

class ThemeModeSetter {
  ThemeModeSetter(this._ref);

  final Ref _ref;

  Future<void> call(AppThemeMode mode) => set(mode);

  Future<void> set(AppThemeMode mode) =>
      _ref.read(themeModeControllerProvider.notifier).set(mode);

  Future<void> waitUntilReady() =>
      _ref.read(themeModeControllerProvider.notifier).ready();
}
