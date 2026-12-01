import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/presentation/payment_history_page.dart';
import 'package:sruu/features/rentals/presentation/pdf_receipt_service.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-36 · Historial de pagos y comprobantes.
void main() {
  group('HU-36 Historial de pagos y comprobantes', () {
    group('Unitarias', () {
      test(
        'solo incluye rentas pagadas, de la más reciente a la más antigua',
        () async {
          final repo = MockRentalRepository();
          await confirmedRental(repo, renterId: 'u-h', listingId: 'l-h1');
          await Future<void>.delayed(const Duration(milliseconds: 5));
          final second = await confirmedRental(
            repo,
            renterId: 'u-h',
            listingId: 'l-h2',
          );
          await repo.request(
            renterId: 'u-h',
            renterName: 'H',
            request: rentalRequest('l-h3'),
          );

          final history = await repo.listPaymentHistory('u-h');
          expect(history, hasLength(2));
          expect(history.first.id, second.id);
          expect(history.every((r) => r.payment != null), isTrue);
        },
      );

      test('el comprobante se genera como PDF', () async {
        final repo = MockRentalRepository();
        final rental = await confirmedRental(repo);
        final bytes = await PdfReceiptService.generateReceiptPdf(rental);
        expect(bytes.length, greaterThan(500));
        expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
      });
    });

    group('Integración', () {
      test('pagar una renta la agrega al historial del Rentador', () async {
        final container = appContainer();
        await approveAs(container, Cuentas.laura, 'r-2');
        await switchTo(container, Cuentas.demo);
        final before = await container.read(paymentHistoryProvider.future);

        await container.read(rentalActionsProvider).pay('r-2');

        final after = await container.read(paymentHistoryProvider.future);
        expect(after.length, before.length + 1);
        expect(after.first.id, 'r-2');
      });

      testWidgets('la pantalla lista pagos con estado, fecha y comprobante', (
        tester,
      ) async {
        final container = appContainer();
        await tester.runAsync(() => signIn(container));
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PaymentHistoryPage()),
          ),
        );
        await settle(tester);

        expect(find.text('Historial de Pagos'), findsOneWidget);
        expect(find.textContaining('Estuche de dibujo'), findsWidgets);
        expect(find.text('Comprobante PDF'), findsWidgets);
        expect(find.text('Compartir'), findsWidgets);
      });
    });
  });
}
