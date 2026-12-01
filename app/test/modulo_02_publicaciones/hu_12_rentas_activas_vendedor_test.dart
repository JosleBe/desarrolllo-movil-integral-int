import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-12 · Consultar mis rentas activas (Vendedor).
void main() {
  group('HU-12 Consultar mis rentas activas', () {
    group('Unitarias', () {
      test('lista solo las rentas de los artículos del Vendedor', () async {
        final repo = MockRentalRepository();
        final rentals = await repo.listForSeller('u-demo');
        expect(rentals, isNotEmpty);
        expect(rentals.every((r) => r.ownerId == 'u-demo'), isTrue);
      });

      test('cada renta trae artículo, rentador, fechas y estado', () async {
        final repo = MockRentalRepository();
        final rental = (await repo.listForSeller('u-demo')).first;
        expect(rental.listingTitle, isNotEmpty);
        expect(rental.renterName, isNotEmpty);
        expect(rental.endDate.isAfter(rental.startDate), isTrue);
        expect(rental.status.label, isNotEmpty);
      });
    });

    group('Integración', () {
      test('filtra por estado y vuelve a mostrar todas', () async {
        final container = appContainer();
        await signIn(container);
        final all = await container.read(sellerRentalsProvider.future);

        container.read(rentalFilterProvider.notifier).set(RentalStatus.onRent);
        final onRent = await container.read(sellerRentalsProvider.future);
        container
            .read(rentalFilterProvider.notifier)
            .set(RentalStatus.returned);
        final returned = await container.read(sellerRentalsProvider.future);
        container.read(rentalFilterProvider.notifier).set(null);
        final again = await container.read(sellerRentalsProvider.future);

        expect(onRent, isNotEmpty);
        expect(onRent.every((r) => r.status == RentalStatus.onRent), isTrue);
        expect(
          returned.every((r) => r.status == RentalStatus.returned),
          isTrue,
        );
        expect(again.length, all.length);
      });

      test('otro Vendedor no ve las rentas ajenas', () async {
        final container = appContainer();
        await signIn(container, Cuentas.pedro);
        final rentals = await container.read(sellerRentalsProvider.future);
        expect(rentals.every((r) => r.ownerId == 'u-pedro'), isTrue);
      });
    });
  });
}
