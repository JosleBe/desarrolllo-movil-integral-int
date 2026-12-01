import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/reception/data/qr_validator.dart';
import 'package:sruu/features/reception/domain/qr_validation.dart';
import 'package:sruu/features/reception/presentation/providers/reception_providers.dart';
import 'package:sruu/features/reception/presentation/scan_page.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-18 · Escanear y validar el QR (RF-12, RNF-03, RNF-04).
void main() {
  group('HU-18 Escanear y validar el QR', () {
    group('Unitarias', () {
      test('un QR válido devuelve artículo, rentador y vendedor', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        final result = await QrValidator(
          repo,
        ).validateForPickup(rental.ticket!.payload);

        expect(result, isA<QrValid>());
        final valid = result as QrValid;
        expect(valid.rental.listingTitle, 'Artículo de prueba');
        expect(valid.rental.renterName, 'Rentador');
        expect(valid.rental.ownerName, 'Vendedor');
        expect(valid.token, rental.ticket!.token);
      });

      test('la validación responde en menos de 2 segundos', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        final watch = Stopwatch()..start();
        await QrValidator(repo).validateAny(rental.ticket!.payload);
        watch.stop();
        expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      });

      test('rechaza QR con formato falso', () async {
        final repo = MockRentalRepository();
        for (final payload in ['', 'hola', 'OTRO|a|pickup|b', 'SRUU|a|b']) {
          final result = await QrValidator(repo).validateAny(payload);
          expect(
            (result as QrRejected).reason,
            QrRejectionReason.malformed,
            reason: payload,
          );
        }
      });

      test('rechaza token inexistente y firma alterada', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        final t = rental.ticket!;
        final validator = QrValidator(repo);

        final unknown = await validator.validateAny('SRUU|nope|pickup|x');
        final forged = await validator.validateAny(
          'SRUU|${t.token}|pickup|firma-falsa',
        );
        expect((unknown as QrRejected).reason, QrRejectionReason.notFound);
        expect((forged as QrRejected).reason, QrRejectionReason.badSignature);
      });

      test('rechaza el QR de otra fase', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        final result = await QrValidator(
          repo,
        ).validateForReturn(rental.ticket!.payload);
        expect((result as QrRejected).reason, QrRejectionReason.wrongPhase);
      });
    });

    group('Integración', () {
      test('Recepción valida el boleto emitido por el flujo de pago', () async {
        final container = appContainer();
        await signIn(container);
        final repo =
            container.read(rentalRepositoryProvider) as MockRentalRepository;

        final result = await container
            .read(receptionActionsProvider)
            .validatePickup(repo.seedPickupPayload);

        expect(result, isA<QrValid>());
      });

      for (final (name, size) in [
        ('móvil', const Size(390, 844)),
        ('tablet', const Size(1024, 1366)),
      ]) {
        testWidgets(
          'la pantalla de escaneo valida y abre la transacción en $name',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final container = appContainer();
            await tester.runAsync(() => signIn(container));

            await withoutCamera(() async {
              await tester.pumpWidget(
                UncontrolledProviderScope(
                  container: container,
                  child: const MaterialApp(home: ScanPage(standalone: true)),
                ),
              );
              await settle(tester);
              await tester.tap(find.text('Usar un QR de ejemplo'));
              await tester.pump();
              await tester.ensureVisible(find.text('Validar QR'));
              await tester.tap(find.text('Validar QR'));
              await settle(tester);

              expect(find.text('Transacción'), findsOneWidget);
              expect(find.text('Rentador'), findsWidgets);
              expect(find.text('Vendedor'), findsWidgets);
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            });
          },
        );
      }

      testWidgets('un QR falso avisa al operador', (tester) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await withoutCamera(() async {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const MaterialApp(home: ScanPage(standalone: true)),
            ),
          );
          await settle(tester);
          await tester.enterText(find.byType(TextField), 'SRUU|falso|pickup|x');
          await tester.ensureVisible(find.text('Validar QR'));
          await tester.tap(find.text('Validar QR'));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 500));

          expect(find.textContaining('QR rechazado'), findsOneWidget);
          expect(find.text('Transacción'), findsNothing);
          await tester.pumpWidget(const SizedBox());
        });
      });
    });
  });
}
