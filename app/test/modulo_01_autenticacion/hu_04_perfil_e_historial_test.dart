import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/catalog/presentation/providers/catalog_providers.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-04 · Gestión de perfil e historial (perfil restringido).
void main() {
  group('HU-04 Gestión de perfil e historial', () {
    group('Unitarias', () {
      test('edita nombre y teléfono pero conserva el correo', () async {
        final auth = freshAuthRepository();
        final before = await auth.login(
          email: Cuentas.demo.$1,
          password: Cuentas.demo.$2,
        );

        final after = await auth.updateProfile(
          fullName: '  Demo Editado ',
          phone: ' 7770000000 ',
        );

        expect(after.fullName, 'Demo Editado');
        expect(after.phone, '7770000000');
        expect(after.email, before.email);
        expect(after.id, before.id);
      });

      test('sin sesión no se puede editar el perfil', () async {
        final auth = freshAuthRepository();
        await expectLater(
          auth.updateProfile(fullName: 'X'),
          throwsA(isA<Exception>()),
        );
      });
    });

    group('Integración', () {
      test('la edición se refleja en el estado de sesión', () async {
        final container = appContainer();
        await signIn(container);

        final ok = await container
            .read(authControllerProvider.notifier)
            .updateProfile(fullName: 'Demo Nuevo', phone: '7779998888');

        expect(ok, isTrue);
        final user = container.read(authControllerProvider).user!;
        expect(user.fullName, 'Demo Nuevo');
        expect(user.email, Cuentas.demo.$1);
      });

      test('el historial reúne rentas y publicaciones con su estado', () async {
        final container = appContainer();
        await signIn(container);

        final bookings = await container.read(myRentalsProvider.future);
        final received = await container.read(sellerRentalsProvider.future);
        final listings = await container.read(myListingsProvider.future);

        expect(bookings, isNotEmpty, reason: 'rentas como Rentador');
        expect(received, isNotEmpty, reason: 'rentas como Vendedor');
        expect(listings, isNotEmpty, reason: 'publicaciones propias');
        for (final rental in [...bookings, ...received]) {
          expect(rental.status.label, isNotEmpty);
        }
        for (final listing in listings) {
          expect(listing.status.label, isNotEmpty);
        }
      });

      testWidgets('perfil: correo bloqueado y historial visible', (
        tester,
      ) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await tester.tap(find.byTooltip('Mi perfil'));
        await settle(tester);

        final email = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Correo institucional'),
        );
        expect(email.enabled, isFalse);
        expect(find.text('El correo no se puede modificar'), findsOneWidget);
        expect(find.text('Mi historial'), findsOneWidget);
        expect(find.text('Mis solicitudes de renta'), findsOneWidget);
        expect(find.text('Mis publicaciones'), findsOneWidget);
      });

      testWidgets(
        'un perfil sin permisos navega el historial en solo lectura',
        (tester) async {
          await pumpSruuApp(tester);
          // Cuenta nueva verificada sin permisos: perfil restringido.
          await tester.tap(find.text('Crear una cuenta'));
          await settle(tester);
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Nombre completo'),
            'Rita Restringida',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Correo institucional'),
            'rita@utez.edu.mx',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Contraseña'),
            'password1',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Confirmar contraseña'),
            'password1',
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Registrarme'));
          await settle(tester);
          await tester.tap(find.widgetWithText(FilledButton, 'Verificar'));
          await settle(tester);
          await loginThroughUi(tester, ('rita@utez.edu.mx', 'password1'));
          await settle(tester);

          await tester.tap(find.byTooltip('Mi perfil'));
          await settle(tester);

          expect(find.text('Mi historial'), findsOneWidget);
          expect(find.text('Solo lectura'), findsNWidgets(3));
        },
      );
    });
  });
}
