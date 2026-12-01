import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-16 · Cancelar una solicitud antes de pagar (RN-04).
void main() {
  group('HU-16 Cancelar una solicitud antes de pagar', () {
    group('Unitarias', () {
      test('una solicitud no pagada pasa a CANCELADA', () async {
        final repo = MockRentalRepository();
        final r = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-c'),
        );
        expect(r.canCancel, isTrue);
        final cancelled = await repo.cancel(rentalId: r.id);
        expect(cancelled.status, RentalStatus.cancelled);
      });

      test('el lapso queda libre para otro Rentador', () async {
        final repo = MockRentalRepository();
        final r = await repo.request(
          renterId: 'u-r',
          renterName: 'R',
          request: rentalRequest('l-libre'),
        );
        await repo.cancel(rentalId: r.id);

        final other = await repo.request(
          renterId: 'u-o',
          renterName: 'O',
          request: rentalRequest('l-libre'),
        );
        expect(other.status, RentalStatus.pendingApproval);
        expect(await repo.hasBlockingRentals('l-libre'), isTrue);
      });

      test(
        'después del pago ya no se puede cancelar con esta opción',
        () async {
          final repo = MockRentalRepository();
          final paid = await confirmedRental(repo);
          expect(paid.canCancel, isFalse);
          await expectLater(
            repo.cancel(rentalId: paid.id),
            throwsA(isA<InvalidRentalTransition>()),
          );
        },
      );
    });

    group('Integración', () {
      test('el Rentador cancela y su listado se actualiza', () async {
        final container = appContainer();
        await signIn(container);

        await container.read(rentalActionsProvider).cancel('r-2');

        final mine = await container.read(myRentalsProvider.future);
        expect(
          mine.firstWhere((r) => r.id == 'r-2').status,
          RentalStatus.cancelled,
        );
      });
    });
  });
}
