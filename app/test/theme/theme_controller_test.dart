import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sruu/core/theme/theme_controller.dart';
import 'package:sruu/core/widgets/app_theme_scope.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('guarda y restaura el modo oscuro entre contenedores', () async {
    final first = ProviderContainer();
    await first.read(themeModeControllerProvider.notifier).ready();

    expect(first.read(themeModeProvider), AppThemeMode.system);

    await first.read(setThemeModeProvider)(AppThemeMode.dark);
    await first.read(themeModeControllerProvider.notifier).ready();

    expect(first.read(themeModeProvider), AppThemeMode.dark);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(ThemeModeController.storageKey), 'dark');
    first.dispose();

    final second = ProviderContainer();
    await second.read(themeModeControllerProvider.notifier).ready();

    expect(second.read(themeModeProvider), AppThemeMode.dark);
    second.dispose();
  });

  test('ignora valores guardados no válidos', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ThemeModeController.storageKey: 'invalido',
    });
    final container = ProviderContainer();

    await container.read(themeModeControllerProvider.notifier).ready();

    expect(container.read(themeModeProvider), AppThemeMode.system);
    container.dispose();
  });

  testWidgets('AppThemeScope aplica el tema guardado', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ThemeModeController.storageKey: 'dark',
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AppThemeScope(child: Scaffold(body: Text('tema'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final theme = Theme.of(tester.element(find.text('tema')));
    expect(theme.brightness, Brightness.dark);
  });
}
