import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/account.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/credit_balance.dart';
import 'package:sruu/features/rentals/domain/notification_service.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';

void main() {
  late NotificationEventStore store;
  late MockRentalRepository repo;

  setUp(() {
    store = NotificationEventStore();
    repo = MockRentalRepository(
      notificationService: RecordingNotificationService(store),
    );
  });

  Future<Rental> approvedRental({String listingId = 'l-hu40'}) async {
    final now = DateTime.now();
    final pending = await repo.request(
      renterId: 'u-ren',
      renterName: 'Rentador',
      request: RentalRequest(
        listingId: listingId,
        period: RentalPeriod.day,
        startDate: now.add(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 2)),
      ),
    );
    return repo.approve(rentalId: pending.id);
  }

  Future<Rental> confirmedRental({String listingId = 'l-hu40'}) async {
    final approved = await approvedRental(listingId: listingId);
    return repo.pay(rentalId: approved.id);
  }

  group('HU-40 crédito por cancelación del vendedor', () {
    test('acredita saldo, crea movimiento e invalida el QR', () async {
      final rental = await confirmedRental();

      final cancelled = await repo.cancelBySeller(
        rentalId: rental.id,
        creditAmount: 120,
        reason: 'Artículo no disponible',
      );
      final balance = await repo.getCreditBalance('u-ren');

      expect(cancelled.status, RentalStatus.cancelled);
      expect(cancelled.qrInvalidated, isTrue);
      expect(cancelled.ticket!.used, isTrue);
      expect(balance.balance, 120);
      expect(balance.movements, hasLength(1));
      expect(balance.movements.single.type, BalanceMovementType.credit);
      expect(balance.movements.single.rentalId, rental.id);

      final notice = store
          .forUser('u-ren')
          .firstWhere((item) => item.type == NotificationType.credit);
      expect(notice.targetId, rental.id);
      expect(notice.message, contains('120.00'));
    });

    test('el pago permite usar el saldo acreditado', () async {
      final cancelledRental = await confirmedRental(listingId: 'l-origen');
      await repo.cancelBySeller(rentalId: cancelledRental.id, creditAmount: 60);

      final rental = await approvedRental(listingId: 'l-pago');
      final paid = await repo.pay(rentalId: rental.id, useCredit: 10);
      final balance = await repo.getCreditBalance('u-ren');

      expect(paid.payment!.creditApplied, 10);
      expect(paid.creditApplied, 10);
      expect(balance.balance, 50);
      expect(balance.movements.where((item) => item.isDebit).length, 1);
      final notice = store
          .forUser('u-ren')
          .firstWhere((item) => item.type == NotificationType.payment);
      expect(notice.targetId, rental.id);
    });

    test('rechaza usar más saldo del disponible', () async {
      final rental = await approvedRental();
      expect(
        () => repo.pay(rentalId: rental.id, useCredit: 10),
        throwsA(isA<InsufficientCredit>()),
      );
    });
  });

  group('HU-39 cargo por retraso', () {
    test('la devolución registra el cargo y avisa', () async {
      final rental = await confirmedRental();
      await repo.receiveFromSeller(
        rentalId: rental.id,
        itemCondition: 'Buen estado',
        receivedBy: 'Recepción',
      );
      await repo.deliverToRenter(
        rentalId: rental.id,
        scannedToken: rental.ticket!.token,
      );

      final returnedAt = rental.dueAt.add(const Duration(days: 2, hours: 1));
      final returned = await repo.registerReturn(
        rentalId: rental.id,
        itemCondition: 'Sin daños',
        returnedAt: returnedAt,
        dailyLateFee: 10,
      );

      expect(returned.status, RentalStatus.returned);
      expect(returned.lateFee, 30);
      expect(returned.returnedAt, returnedAt);
      final notice = store
          .forUser('u-ren')
          .firstWhere((item) => item.type == NotificationType.lateFee);
      expect(notice.targetId, rental.id);
    });

    test('aplica saldo disponible al cargo por retraso', () async {
      final source = await confirmedRental(listingId: 'l-credito');
      await repo.cancelBySeller(rentalId: source.id, creditAmount: 20);

      final rental = await confirmedRental(listingId: 'l-devolucion');
      await repo.receiveFromSeller(
        rentalId: rental.id,
        itemCondition: 'ok',
        receivedBy: 'Recepción',
      );
      await repo.deliverToRenter(
        rentalId: rental.id,
        scannedToken: rental.ticket!.token,
      );

      final returned = await repo.registerReturn(
        rentalId: rental.id,
        itemCondition: 'ok',
        returnedAt: rental.dueAt.add(const Duration(days: 1)),
        dailyLateFee: 50,
      );
      final balance = await repo.getCreditBalance('u-ren');

      expect(returned.lateFee, 50);
      expect(returned.creditApplied, 20);
      expect(balance.balance, 0);
    });
  });
}
