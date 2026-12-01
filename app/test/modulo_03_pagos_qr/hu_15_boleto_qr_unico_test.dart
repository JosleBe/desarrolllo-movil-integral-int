import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/qr_ticket.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/ticket_page.dart';

import '../_support/sruu_test_harness.dart';

/// HU-15 · Recibir mi boleto con QR único (RF-11, RNF-05).
void main() {
  group('HU-15 Recibir mi boleto con QR único', () {
    group('Unitarias', () {
      test('sin pago confirmado no hay boleto', () async {
        final repo = MockRentalRepository();
        final pending = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-q'),
        );
        final approved = await repo.approve(rentalId: pending.id);
        expect(pending.ticket, isNull);
        expect(approved.ticket, isNull);
      });

      test(
        'al confirmarse se emite un QR firmado de la fase de entrega',
        () async {
          final repo = MockRentalRepository();
          final rental = await confirmedRental(repo);
          final ticket = rental.ticket!;

          expect(ticket.phase, QrPhase.pickup);
          expect(ticket.signature, isNotEmpty);
          expect(
            ticket.payload,
            'SRUU|${ticket.token}|pickup|${ticket.signature}',
          );
          expect(ticket.isValidAt(DateTime.now()), isTrue);
        },
      );

      test('cada boleto es único', () async {
        final repo = MockRentalRepository();
        final tokens = <String>{};
        for (var i = 0; i < 5; i++) {
          final r = await confirmedRental(repo, listingId: 'l-u$i');
          tokens.add(r.ticket!.token);
        }
        expect(tokens, hasLength(5));
      });
    });

    group('Integración', () {
      testWidgets('el Rentador consulta su boleto desde su cuenta', (
        tester,
      ) async {
        final container = appContainer();
        late String rentalId;
        await tester.runAsync(() async {
          await approveAs(container, Cuentas.laura, 'r-2');
          await switchTo(container, Cuentas.demo);
          rentalId =
              (await container.read(rentalActionsProvider).pay('r-2')).id;
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: TicketPage(rentalId: rentalId)),
          ),
        );
        await settle(tester);

        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.textContaining('Referencia de pago'), findsOneWidget);
      });

      testWidgets('una renta sin pagar indica que el boleto no está listo', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: TicketPage(rentalId: 'r-2')),
          ),
        );
        await settle(tester);

        expect(find.text('Boleto no disponible'), findsOneWidget);
        expect(find.byType(QrImageView), findsNothing);
      });
    });
  });
}
