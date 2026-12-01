import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/auth/presentation/providers/account_providers.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/catalog/presentation/providers/listing_actions.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-13 · Solicitar una renta (RF-09, RN-04).
void main() {
  group('HU-13 Solicitar una renta', () {
    group('Unitarias', () {
      test('la solicitud crea la renta pendiente con su historial', () async {
        final repo = MockRentalRepository();
        final rental = await repo.request(
          renterId: 'u-r',
          renterName: 'Rentador',
          request: rentalRequest('l-nuevo'),
        );
        // Con HU-38 la SOLICITADA espera la aprobación del Vendedor.
        expect(rental.status, RentalStatus.pendingApproval);
        expect(rental.canPay, isFalse);
        expect(rental.history.single.status, RentalStatus.pendingApproval);
      });

      test('no permite reservar un lapso que se traslapa (RN-04)', () async {
        final repo = MockRentalRepository();
        await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-z', days: 3),
        );
        await expectLater(
          repo.request(
            renterId: 'u-otro',
            renterName: 'Otro',
            request: rentalRequest(
              'l-z',
              startIn: const Duration(days: 2),
              days: 3,
            ),
          ),
          throwsA(isA<DateOverlap>()),
        );
      });

      test('lapsos contiguos sí se permiten', () async {
        final repo = MockRentalRepository();
        final first = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-c', days: 2),
        );
        final second = await repo.request(
          renterId: 'u-o',
          renterName: 'O',
          request: RentalRequest(
            listingId: 'l-c',
            period: RentalPeriod.day,
            startDate: first.endDate,
            endDate: first.endDate.add(const Duration(days: 1)),
          ),
        );
        expect(second.status, RentalStatus.pendingApproval);
      });

      test('rechaza fechas con fin antes del inicio', () async {
        final repo = MockRentalRepository();
        final now = DateTime.now();
        await expectLater(
          repo.request(
            renterId: 'u-r',
            renterName: 'R',
            request: RentalRequest(
              listingId: 'l-1',
              period: RentalPeriod.day,
              startDate: now.add(const Duration(days: 2)),
              endDate: now.add(const Duration(days: 1)),
            ),
          ),
          throwsA(isA<InvalidDateRange>()),
        );
      });

      test(
        'si el artículo deja de estar disponible pasa a RECHAZADA',
        () async {
          final repo = MockRentalRepository();
          final rental = await repo.request(
            renterId: 'u-r',
            renterName: 'R',
            request: rentalRequest('l-p'),
          );
          final rejected = await repo.rejectPendingForListing(
            listingId: 'l-p',
            reason: 'El artículo ya no está disponible',
          );
          expect(rejected.single.id, rental.id);
          expect(rejected.single.status, RentalStatus.rejected);
          expect(rejected.single.rejectionReason, isNotEmpty);
        },
      );
    });

    group('Integración', () {
      test('el Rentador solicita y el Vendedor recibe la solicitud', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final listing = await container
            .read(listingActionsProvider)
            .create(draftListing(title: 'Brújula'));
        await switchTo(container, Cuentas.laura);

        final rental = await container
            .read(rentalActionsProvider)
            .request(
              rentalRequest(
                listing.id,
                ownerId: listing.ownerId,
                ownerName: listing.ownerName,
                title: listing.title,
              ),
              listing: listing,
            );
        final mine = await container.read(myRentalsProvider.future);
        expect(mine.map((r) => r.id), contains(rental.id));

        await switchTo(container, Cuentas.pedro);
        final inbox = await container.read(sellerRentalsProvider.future);
        expect(inbox.map((r) => r.id), contains(rental.id));
        final notices = await container.read(notificationsProvider.future);
        expect(
          notices.any((n) => n.title == 'Nueva solicitud de renta'),
          isTrue,
        );
      });

      test(
        'al pausarse el artículo el Rentador es notificado del rechazo',
        () async {
          final container = appContainer();
          await signIn(container, Cuentas.pedro);
          final listing = await container
              .read(listingActionsProvider)
              .create(draftListing(title: 'Lupa'));
          await switchTo(container, Cuentas.laura);
          await container
              .read(rentalActionsProvider)
              .request(
                rentalRequest(listing.id, ownerId: listing.ownerId),
                listing: listing,
              );

          await switchTo(container, Cuentas.pedro);
          await container
              .read(listingActionsProvider)
              .setStatus(listing.id, ListingStatus.paused);

          await switchTo(container, Cuentas.laura);
          final notices = await container.read(notificationsProvider.future);
          expect(
            notices.any((n) => n.type == NotificationType.rejected),
            isTrue,
          );
        },
      );

      testWidgets('la UI crea la solicitud desde el detalle', (tester) async {
        await pumpSruuApp(tester);
        await loginThroughUi(tester);
        await tester.tap(find.text('Multímetro digital').first);
        await settle(tester);
        final solicitar = find.widgetWithText(FilledButton, 'Solicitar renta');
        await tester.scrollUntilVisible(solicitar, 200);
        await tester.tap(solicitar);
        await settle(tester);

        final enviar = find.widgetWithText(FilledButton, 'Solicitar');
        await tester.ensureVisible(enviar);
        await tester.pump();
        await tester.tap(enviar);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }

        expect(
          find.text(
            'Solicitud enviada. Podrás pagar cuando el vendedor la apruebe.',
          ),
          findsOneWidget,
        );
        await settle(tester);
        expect(find.text('Fechas y horarios'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
