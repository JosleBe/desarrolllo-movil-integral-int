import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/rentals/data/api_rental_repository.dart';
import 'package:sruu/features/rentals/data/stripe_card_sheet.dart';
import 'package:sruu/features/rentals/domain/credit_balance.dart';
import 'package:sruu/features/rentals/domain/earnings_period.dart';
import 'package:sruu/features/rentals/domain/qr_ticket.dart';
import 'package:sruu/features/rentals/domain/rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';

import '../_support/fake_api_server.dart';

/// Rentas contra la API (HU-12 a HU-21, HU-36 a HU-40).
void main() {
  late FakeApiServer server;
  late ApiRentalRepository repo;

  setUp(() {
    server = FakeApiServer();
    repo = ApiRentalRepository(server.dio());
  });

  group('Solicitud y respuesta del Vendedor (HU-13, HU-38)', () {
    test('envía periodo y fechas en UTC y traduce la renta', () async {
      server.on('POST', '/rentals', 201,
          rentalJson(status: 'PENDING_APPROVAL', paymentReference: null));
      final start = DateTime.utc(2026, 11, 4, 16);

      final rental = await repo.request(
        renterId: 'u-renter',
        renterName: 'Rubén',
        request: RentalRequest(
          listingId: 'l-1',
          period: RentalPeriod.day,
          startDate: start,
          endDate: start.add(const Duration(days: 2)),
        ),
      );

      expect(server.bodyOf('POST', '/rentals'), {
        'listingId': 'l-1',
        'period': 'DAY',
        'startAt': '2026-11-04T16:00:00.000Z',
        'endAt': '2026-11-06T16:00:00.000Z',
      });
      expect(rental.status, RentalStatus.pendingApproval);
      expect(rental.amount, 120);
      expect(rental.payment, isNull);
    });

    test('el traslape y la falta de permiso llegan como errores del dominio',
        () async {
      server.on('POST', '/rentals', 409,
          {'code': 'DATE_OVERLAP', 'message': 'Ocupado'});
      final req = RentalRequest(
        listingId: 'l-1',
        period: RentalPeriod.day,
        startDate: DateTime(2026, 11, 4),
        endDate: DateTime(2026, 11, 5),
      );
      await expectLater(
        repo.request(renterId: 'u', renterName: 'R', request: req),
        throwsA(isA<DateOverlap>()),
      );
      server.on('POST', '/rentals', 403, {
        'code': 'RENTER_PERMISSION_REQUIRED',
        'message': 'Necesitas el permiso de Rentador activo para rentar.',
      });
      await expectLater(
        repo.request(renterId: 'u', renterName: 'R', request: req),
        throwsA(
          isA<RentalNotAllowed>().having(
            (e) => e.message,
            'mensaje',
            contains('Rentador'),
          ),
        ),
      );
    });

    test('rechazar envía el motivo', () async {
      server.on('POST', '/rentals/r-1/reject', 200,
          rentalJson(status: 'REJECTED', paymentReference: null)
            ..['rejectionReason'] = 'En mantenimiento');
      final rental = await repo.reject(rentalId: 'r-1', reason: 'En mantenimiento');
      expect(server.bodyOf('POST', '/rentals/r-1/reject'),
          {'reason': 'En mantenimiento'});
      expect(rental.rejectionReason, 'En mantenimiento');
      expect(rental.isRejected, isTrue);
    });
  });

  group('Pago y boleto (HU-14, HU-15)', () {
    test('un pago fallido no confirma la renta', () async {
      server.on('POST', '/rentals/r-1/pay', 402,
          {'code': 'PAYMENT_FAILED', 'message': 'Rechazado'});
      await expectLater(
        repo.pay(rentalId: 'r-1', forceSuccess: false),
        throwsA(isA<PaymentFailed>()),
      );
      expect(server.bodyOf('POST', '/rentals/r-1/pay'),
          {'useBalance': false, 'simulateFailure': true});
    });

    test('tras pagar trae el boleto firmado del servidor', () async {
      final payload =
          'SRUU|3f1c1a52-1d7e-4b5f-9a50-6b1e1f0c2b3a|PICKUP|${'a1b2c3d4' * 8}';
      server.on('POST', '/rentals/r-1/checkout', 200, {'next': 'PAID'});
      server.on('GET', '/rentals/r-1', 200, rentalJson(history: [
        {'status': 'PAID', 'actorName': 'Rubén', 'at': '2026-11-03T16:00:00Z'},
        {'status': 'CONFIRMED', 'actorName': 'Sistema', 'at': '2026-11-03T16:00:00Z'},
      ]));
      server.on('GET', '/rentals/r-1/ticket', 200, {
        'rentalId': 'r-1',
        'phase': 'PICKUP',
        'payload': payload,
        'expiresAt': '2099-01-01T00:00:00Z',
        'state': 'VALID',
      });

      final rental = await repo.pay(rentalId: 'r-1', useCredit: 50);

      expect(server.bodyOf('POST', '/rentals/r-1/checkout')['useBalance'], isTrue);
      expect(rental.status, RentalStatus.confirmed);
      expect(rental.payment!.reference, 'PAY-1');
      expect(rental.history.map((e) => e.status),
          [RentalStatus.paid, RentalStatus.confirmed]);
      expect(rental.activeTicket!.payload, payload,
          reason: 'el QR muestra exactamente lo que firmó el servidor');
      expect(rental.activeTicket!.phase, QrPhase.pickup);
      expect(rental.activeTicket!.isValidAt(DateTime.now()), isTrue);
    });

    test('quien no es el Rentador ve la renta sin boleto', () async {
      server.on('GET', '/rentals/r-1', 200, rentalJson());
      server.on('GET', '/rentals/r-1/ticket', 403, {'code': 'FORBIDDEN'});
      final rental = await repo.findById('r-1');
      expect(rental!.ticket, isNull);
    });

    test('ya entregada, el boleto vigente es el de devolución', () async {
      server.on('GET', '/rentals/r-1', 200, rentalJson(status: 'ON_RENT'));
      server.on('GET', '/rentals/r-1/ticket', 200, {
        'phase': 'RETURN',
        'payload': 'SRUU|3f1c1a52-1d7e-4b5f-9a50-6b1e1f0c2b3a|RETURN|ff',
        'expiresAt': '2099-01-01T00:00:00Z',
        'state': 'VALID',
      });
      final rental = await repo.findById('r-1');
      expect(rental!.activeTicket!.phase, QrPhase.returnItem);
      expect(rental.status, RentalStatus.onRent);
    });

    test('una renta inexistente devuelve null', () async {
      expect(await repo.findById('nope'), isNull);
    });
  });

  group('Consultas (HU-12, HU-36, HU-37, HU-40)', () {
    test('cada listado usa su ruta', () async {
      server.on('GET', '/rentals/mine', 200, [rentalJson()]);
      server.on('GET', '/rentals/received', 200,
          [rentalJson(status: 'COMPLETED')]);
      server.on('GET', '/rentals/payments', 200, [rentalJson()]);
      server.on('GET', '/admin/rentals', 200,
          [rentalJson(), rentalJson(id: 'r-2', status: 'INCIDENT')]);

      expect((await repo.listForRenter('x')).single.id, 'r-1');
      expect((await repo.listForSeller('x')).single.status, RentalStatus.finished);
      expect(await repo.listPaymentHistory('x'), hasLength(1));
      expect((await repo.listAll()).last.status, RentalStatus.incident);
    });

    test('ganancias por periodo y artículo', () async {
      server.on('GET', '/rentals/earnings', 200, {
        'total': 90,
        'rentals': 2,
        'byListing': [
          {'listingId': 'l-1', 'listingTitle': 'Calculadora', 'total': 90, 'rentals': 2},
        ],
        'points': [
          {'date': '2026-11-03', 'amount': 30},
          {'date': '2026-11-04', 'amount': 60},
        ],
      });

      final earnings = await repo.getSellerEarnings(
        ownerId: 'u-owner',
        period: EarningsPeriod.month,
        listingId: 'l-1',
      );

      expect(server.last('GET', '/rentals/earnings').queryParameters,
          {'period': 'MONTH', 'listingId': 'l-1'});
      expect(earnings.totalEarnings, 90);
      expect(earnings.byListing.single.completedRentalsCount, 2);
      expect(earnings.chartPoints.map((p) => p.amount), [30, 60]);
    });

    test('saldo a favor con sus movimientos', () async {
      server.on('GET', '/account/balance', 200, {
        'balance': 50,
        'movements': [
          {'id': 'm1', 'type': 'CREDIT', 'amount': 80, 'description': 'Cancelación',
           'createdAt': '2026-11-03T16:00:00Z'},
          {'id': 'm2', 'type': 'DEBIT', 'amount': 30, 'description': 'Pago',
           'createdAt': '2026-11-04T16:00:00Z'},
        ],
      });
      final balance = await repo.getCreditBalance('u');
      expect(balance.balance, 50);
      expect(balance.movements.map((m) => m.type),
          [BalanceMovementType.credit, BalanceMovementType.debit]);
    });

    test('la disponibilidad del catálogo sale del servidor (HU-11)', () async {
      server.on('GET', '/listings', 200, [
        {'id': 'l-1', 'available': false},
        {'id': 'l-2', 'available': true},
      ]);
      final busy = await repo.busyListingIds(
        from: DateTime.utc(2026, 11, 4),
        to: DateTime.utc(2026, 11, 5),
      );
      expect(busy, {'l-1'});
      expect(server.last('GET', '/listings').queryParameters['from'],
          '2026-11-04T00:00:00.000Z');
    });
  });

  group('Recepción (HU-19 a HU-21)', () {
    test('entregar envía el payload escaneado y devolver la condición', () async {
      server.on('POST', '/reception/rentals/r-1/deliver', 200,
          rentalJson(status: 'ON_RENT'));
      server.on('POST', '/reception/rentals/r-1/return', 200,
          {'status': 'RETURNED', 'lateFee': 25});
      server.on('GET', '/rentals/r-1', 200,
          rentalJson(status: 'RETURNED')..['lateFee'] = 25);
      server.on('GET', '/rentals/r-1/ticket', 403, {'code': 'FORBIDDEN'});

      final delivered = await repo.deliverToRenter(
        rentalId: 'r-1',
        scannedToken: 'SRUU|t|PICKUP|s',
      );
      final returned = await repo.registerReturn(
        rentalId: 'r-1',
        itemCondition: 'Sin daños',
        returnedAt: DateTime.utc(2026, 11, 7, 9),
      );

      expect(server.bodyOf('POST', '/reception/rentals/r-1/deliver'),
          {'payload': 'SRUU|t|PICKUP|s'});
      expect(server.bodyOf('POST', '/reception/rentals/r-1/return'), {
        'condition': 'Sin daños',
        'returnedAt': '2026-11-07T09:00:00.000Z',
      });
      expect(delivered.status, RentalStatus.onRent);
      expect(returned.lateFee, 25);
    });

    test('sin red se informa con un mensaje claro', () async {
      server.offline = true;
      await expectLater(
        repo.listForRenter('u'),
        throwsA(isA<RentalServiceError>()),
      );
    });
  });

  group('Pago con tarjeta por Stripe (HU-14)', () {
    test('abre la hoja de pago con el clientSecret y espera la confirmación',
        () async {
      final sheet = _FakeCardSheet();
      repo = ApiRentalRepository(server.dio(), cardSheet: sheet);
      server.on('POST', '/rentals/r-1/checkout', 200, {
        'next': 'REQUIRES_CARD',
        'clientSecret': 'pi_1_secret_x',
        'publishableKey': 'pk_test_x',
        'amount': 80,
      });
      server.on('GET', '/rentals/r-1', 200, rentalJson());

      final rental = await repo.pay(rentalId: 'r-1');

      expect(sheet.clientSecret, 'pi_1_secret_x');
      expect(sheet.publishableKey, 'pk_test_x');
      expect(rental.status, isNot(RentalStatus.approved));
    });

    test('si el Rentador cierra la hoja no se consulta la renta', () async {
      repo = ApiRentalRepository(
        server.dio(),
        cardSheet: _FakeCardSheet(error: const PaymentCancelled()),
      );
      server.on('POST', '/rentals/r-1/checkout', 200, {
        'next': 'REQUIRES_CARD',
        'clientSecret': 'pi_1_secret_x',
        'publishableKey': 'pk_test_x',
      });

      await expectLater(
        repo.pay(rentalId: 'r-1'),
        throwsA(isA<PaymentCancelled>()),
      );
    });

    test('si el webhook no llega a tiempo avisa que se está procesando',
        () async {
      repo = ApiRentalRepository(
        server.dio(),
        cardSheet: _FakeCardSheet(),
        confirmTimeout: Duration.zero,
      );
      server.on('POST', '/rentals/r-1/checkout', 200, {
        'next': 'REQUIRES_CARD',
        'clientSecret': 'pi_1_secret_x',
        'publishableKey': 'pk_test_x',
      });
      server.on('GET', '/rentals/r-1', 200,
          rentalJson(status: 'APPROVED', paymentReference: null));

      await expectLater(
        repo.pay(rentalId: 'r-1'),
        throwsA(isA<PaymentProcessing>()),
      );
    });
  });
}

class _FakeCardSheet extends StripeCardSheet {
  _FakeCardSheet({this.error});

  final Exception? error;
  String? clientSecret;
  String? publishableKey;

  @override
  Future<void> collect({
    required String publishableKey,
    required String clientSecret,
  }) async {
    this.publishableKey = publishableKey;
    this.clientSecret = clientSecret;
    if (error != null) throw error!;
  }
}
