import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sruu/app.dart';
import 'package:sruu/core/theme/app_theme.dart';
import 'package:sruu/core/theme/theme_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-49 · Tema claro/oscuro.
void main() {
  group('HU-49 Tema claro/oscuro', () {
    group('Unitarias', () {
      test('existen temas claro y oscuro diferenciados', () {
        expect(AppTheme.light.brightness, Brightness.light);
        expect(AppTheme.dark.brightness, Brightness.dark);
      });

      test('sin preferencia guardada sigue el tema del sistema', () {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        expect(container.read(themeModeProvider), ThemeMode.system);
      });
    });

    group('Integración', () {
      test('la elección se conserva al reabrir la app', () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final first = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        await first.read(themeModeProvider.notifier).setMode(ThemeMode.dark);
        first.dispose();

        final reopened = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(reopened.dispose);
        expect(reopened.read(themeModeProvider), ThemeMode.dark);

        await reopened
            .read(themeModeProvider.notifier)
            .setMode(ThemeMode.system);
        expect(prefs.getString('theme_mode'), isNull);
      });

      testWidgets('elegir "Oscuro" en el perfil cambia el tema de la app', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        FlutterSecureStorage.setMockInitialValues(<String, String>{});
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const SruuApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await loginThroughUi(tester);
        await tester.tap(find.byTooltip('Mi perfil'));
        await settle(tester);

        final dark = find.text('Oscuro');
        await tester.scrollUntilVisible(
          dark,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(dark);
        await settle(tester);

        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app.themeMode, ThemeMode.dark);
        expect(prefs.getString('theme_mode'), 'dark');
      });
    });
  });
}
