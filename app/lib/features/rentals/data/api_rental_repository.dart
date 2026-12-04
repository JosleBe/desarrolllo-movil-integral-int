import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../../catalog/domain/catalog_enums.dart';
import '../domain/credit_balance.dart';
import '../domain/earnings_period.dart';
import '../domain/payment.dart';
import '../domain/qr_ticket.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import '../domain/rental_status.dart';
import '../domain/seller_earnings.dart';
import 'stripe_card_sheet.dart';

/// Rentas contra el backend (HU-12 a HU-21, HU-36 a HU-40).
///
/// El servidor aplica las reglas (aprobación, traslape, QR firmado, cargo
/// por retraso) y genera los avisos y la bitácora; este repositorio solo
/// traduce entre la API y el dominio.
class ApiRentalRepository implements RentalRepository {
  ApiRentalRepository(
    this._dio, {
    this.cardSheet = const StripeCardSheet(),
    this.confirmTimeout = const Duration(seconds: 20),
  });

  final Dio _dio;

  /// Hoja de pago con tarjeta (sustituible en pruebas).
  final StripeCardSheet cardSheet;

  /// Cuánto esperar la confirmación del webhook tras pagar con tarjeta.
  final Duration confirmTimeout;

  // ---------- Rentador y Vendedor ----------

  @override
  Future<Rental> request({
    required String renterId,
    required String renterName,
    required RentalRequest request,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/rentals',
      data: {
        'listingId': request.listingId,
        'period': request.period.name.toUpperCase(),
        'startAt': ApiJson.iso(request.startDate),
        'endAt': ApiJson.iso(request.endDate),
      },
    );
    return rentalFromJson(res.data!);
  });

  @override
  Future<Rental> approve({required String rentalId}) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/rentals/$rentalId/approve',
    );
    return rentalFromJson(res.data!);
  });

  @override
  Future<Rental> reject({required String rentalId, String? reason}) =>
      _guard(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/rentals/$rentalId/reject',
          data: {'reason': ?reason},
        );
        return rentalFromJson(res.data!);
      });

  @override
  Future<Rental> pay({
    required String rentalId,
    bool forceSuccess = true,
    double useCredit = 0,
  }) => _guard(() async {
    if (!forceSuccess) {
      // Solo desarrollo: el backend lo ignora salvo que permita simular rechazos.
      await _dio.post<Map<String, dynamic>>(
        '/rentals/$rentalId/pay',
        data: {'useBalance': useCredit > 0, 'simulateFailure': true},
      );
      return _required(rentalId);
    }
    final res = await _dio.post<Map<String, dynamic>>(
      '/rentals/$rentalId/checkout',
      data: {'useBalance': useCredit > 0},
    );
    final checkout = res.data!;
    if (checkout['next'] != 'REQUIRES_CARD') return _required(rentalId);

    await cardSheet.collect(
      publishableKey: ApiJson.text(checkout['publishableKey']),
      clientSecret: ApiJson.text(checkout['clientSecret']),
    );
    return _awaitConfirmation(rentalId);
  });

  /// Stripe confirma el cobro al backend por webhook; se consulta la renta
  /// hasta que deje de estar APROBADA o se agote el tiempo.
  Future<Rental> _awaitConfirmation(String rentalId) async {
    final deadline = DateTime.now().add(confirmTimeout);
    while (true) {
      final rental = await _required(rentalId);
      if (rental.status != RentalStatus.approved) return rental;
      if (DateTime.now().isAfter(deadline)) throw const PaymentProcessing();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
  }

  @override
  Future<Rental> cancel({required String rentalId}) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/rentals/$rentalId/cancel',
    );
    return rentalFromJson(res.data!);
  });

  @override
  Future<Rental> cancelBySeller({
    required String rentalId,
    required double creditAmount,
    String? reason,
  }) => _guard(() async {
    // El servidor acredita exactamente lo pagado (HU-40).
    await _dio.post<void>(
      '/rentals/$rentalId/cancel-by-seller',
      data: {
        'reason': reason == null || reason.trim().isEmpty
            ? 'Cancelada por el Vendedor'
            : reason.trim(),
      },
    );
    return _required(rentalId);
  });

  @override
  Future<CreditBalance> getCreditBalance(String userId) => _guard(() async {
    final res = await _dio.get<Map<String, dynamic>>('/account/balance');
    final json = res.data!;
    return CreditBalance(
      balance: ApiJson.number(json['balance']),
      movements: [
        for (final m in ApiJson.list(json['movements']))
          BalanceMovement(
            id: ApiJson.text(m['id']),
            type: ApiJson.text(m['type']).toUpperCase() == 'DEBIT'
                ? BalanceMovementType.debit
                : BalanceMovementType.credit,
            amount: ApiJson.number(m['amount']),
            reason: ApiJson.text(m['description']),
            createdAt: ApiJson.date(m['createdAt']) ?? DateTime.now(),
          ),
      ],
    );
  });

  @override
  Future<List<Rental>> listForRenter(String renterId) => _list('/rentals/mine');

  @override
  Future<List<Rental>> listPaymentHistory(String renterId) =>
      _list('/rentals/payments');

  @override
  Future<List<Rental>> listForSeller(String ownerId) =>
      _list('/rentals/received');

  @override
  Future<List<Rental>> listAll() => _list('/admin/rentals');

  @override
  Future<SellerEarnings> getSellerEarnings({
    required String ownerId,
    EarningsPeriod period = EarningsPeriod.all,
    String? listingId,
  }) => _guard(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/rentals/earnings',
      queryParameters: {
        'period': period.name.toUpperCase(),
        if (listingId != null && listingId.isNotEmpty) 'listingId': listingId,
      },
    );
    final json = res.data!;
    return SellerEarnings(
      ownerId: ownerId,
      period: period,
      totalEarnings: ApiJson.number(json['total']),
      totalRentalsCount: ApiJson.integer(json['rentals']),
      byListing: [
        for (final item in ApiJson.list(json['byListing']))
          ListingEarnings(
            listingId: ApiJson.text(item['listingId']),
            listingTitle: ApiJson.text(item['listingTitle']),
            totalAmount: ApiJson.number(item['total']),
            completedRentalsCount: ApiJson.integer(item['rentals']),
          ),
      ],
      chartPoints: [
        for (final point in ApiJson.list(json['points']))
          if (ApiJson.date(point['date']) case final date?)
            EarningsDataPoint(
              label: '${date.day}/${date.month}',
              amount: ApiJson.number(point['amount']),
              date: date,
            ),
      ],
      selectedListingId: listingId,
    );
  });

  /// Detalle con historial y, para el Rentador, su boleto vigente (HU-15).
  @override
  Future<Rental?> findById(String rentalId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/rentals/$rentalId');
      final rental = rentalFromJson(res.data!);
      if (rental.payment == null) return rental;
      return _withTicket(rental);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _mapError(e);
    }
  }

  Future<Rental> _withTicket(Rental rental) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/rentals/${rental.id}/ticket',
      );
      final ticket = ticketFromJson(res.data!, issuedAt: rental.payment?.paidAt);
      if (ticket == null) return rental;
      return ticket.phase == QrPhase.returnItem
          ? rental.copyWith(returnTicket: ticket)
          : rental.copyWith(ticket: ticket);
    } on DioException catch (e) {
      // Solo el Rentador ve el boleto; Vendedor, Recepción y Admin no.
      final status = e.response?.statusCode;
      if (status == 403 || status == 404) return rental;
      throw _mapError(e);
    }
  }

  // ---------- Recepción (Épica 4) ----------

  /// La validación del QR ocurre en el servidor (`ApiQrValidator`).
  @override
  Future<Rental?> findByQrToken(String token) async => null;

  @override
  Future<Rental> receiveFromSeller({
    required String rentalId,
    required String itemCondition,
    required String receivedBy,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reception/rentals/$rentalId/receive',
      data: {
        'condition': itemCondition.trim().isEmpty
            ? 'Sin observaciones'
            : itemCondition.trim(),
      },
    );
    return rentalFromJson(res.data!);
  });

  /// [scannedToken] es el payload firmado leído del QR (RN-05).
  @override
  Future<Rental> deliverToRenter({
    required String rentalId,
    required String scannedToken,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reception/rentals/$rentalId/deliver',
      data: {'payload': scannedToken},
    );
    return rentalFromJson(res.data!);
  });

  @override
  Future<Rental> registerReturn({
    required String rentalId,
    required String itemCondition,
    DateTime? returnedAt,
    double? dailyLateFee,
  }) => _guard(() async {
    await _dio.post<Map<String, dynamic>>(
      '/reception/rentals/$rentalId/return',
      data: {
        'condition': itemCondition,
        if (returnedAt != null) 'returnedAt': ApiJson.iso(returnedAt),
      },
    );
    return _required(rentalId);
  });

  @override
  Future<Rental> returnToSeller({
    required String rentalId,
    required String handledBy,
  }) => _guard(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/reception/rentals/$rentalId/return-to-seller',
    );
    return rentalFromJson(res.data!);
  });

  /// El servidor pasa la renta a INCIDENCIA al registrar el reporte.
  @override
  Future<Rental> markIncidence({required String rentalId, String? reason}) =>
      _guard(() => _required(rentalId));

  /// El servidor rechaza las solicitudes sin pagar al pausar o moderar.
  @override
  Future<List<Rental>> rejectPendingForListing({
    required String listingId,
    required String reason,
  }) async => const [];

  /// HU-11: lo que el catálogo marca como no disponible en el lapso.
  @override
  Future<Set<String>> busyListingIds({
    required DateTime from,
    required DateTime to,
  }) => _guard(() async {
    final res = await _dio.get<List<dynamic>>(
      '/listings',
      queryParameters: {'from': ApiJson.iso(from), 'to': ApiJson.iso(to)},
    );
    return {
      for (final item in ApiJson.list(res.data))
        if (item['available'] == false) ApiJson.text(item['id']),
    };
  });

  /// El servidor responde 409 si hay rentas que bloquean el borrado.
  @override
  Future<bool> hasBlockingRentals(String listingId) async => false;

  /// El servidor bloquea la baja con rentas o incidencias abiertas.
  @override
  Future<bool> hasOpenRentalsForUser(String userId) async => false;

  // ---------- mapeo ----------

  static Rental rentalFromJson(Map<String, dynamic> json) {
    final start =
        ApiJson.date(json['startAt']) ??
        ApiJson.date(json['dueAt']) ??
        DateTime.now();
    final reference = ApiJson.textOrNull(json['paymentReference']);
    final amount = ApiJson.number(json['amount']);
    return Rental(
      id: ApiJson.text(json['id']),
      listingId: ApiJson.text(json['listingId']),
      listingTitle: ApiJson.text(json['listingTitle'], 'Artículo'),
      renterId: ApiJson.text(json['renterId']),
      renterName: ApiJson.text(json['renterName'], 'Rentador'),
      ownerId: ApiJson.text(json['ownerId']),
      ownerName: ApiJson.text(json['ownerName'], 'Vendedor'),
      period: _period(json['period']),
      startDate: start,
      endDate: ApiJson.date(json['dueAt']) ?? start,
      amount: amount,
      status: statusFromJson(json['status']),
      payment: reference == null
          ? null
          : Payment(
              reference: reference,
              amount: amount,
              paidAt: ApiJson.date(json['paidAt']) ?? start,
            ),
      rejectionReason: ApiJson.textOrNull(json['rejectionReason']),
      returnedAt: ApiJson.date(json['returnedAt']),
      lateFee: ApiJson.number(json['lateFee']),
      qrInvalidated: json['qrInvalidated'] as bool? ?? false,
      itemConditionNote:
          ApiJson.textOrNull(json['returnCondition']) ??
          ApiJson.textOrNull(json['receivedCondition']),
      receivedAt: ApiJson.date(json['receivedAt']),
      history: [
        for (final event in ApiJson.list(json['history']))
          RentalEvent(
            status: statusFromJson(event['status']),
            at: ApiJson.date(event['at']) ?? start,
            actor: ApiJson.textOrNull(event['actorName']),
            note: ApiJson.textOrNull(event['note']),
          ),
      ],
    );
  }

  static RentalStatus statusFromJson(Object? value) =>
      switch (ApiJson.text(value).toUpperCase()) {
        'PENDING_APPROVAL' => RentalStatus.pendingApproval,
        'APPROVED' => RentalStatus.approved,
        'REJECTED' => RentalStatus.rejected,
        'REQUESTED' => RentalStatus.requested,
        'PAID' => RentalStatus.paid,
        'CONFIRMED' => RentalStatus.confirmed,
        'IN_RECEPTION' => RentalStatus.inReception,
        'DELIVERED' => RentalStatus.delivered,
        'ON_RENT' => RentalStatus.onRent,
        'RETURNED' => RentalStatus.returned,
        'COMPLETED' => RentalStatus.finished,
        'CANCELLED' => RentalStatus.cancelled,
        'INCIDENT' => RentalStatus.incident,
        _ => RentalStatus.requested,
      };

  /// Boleto a partir de `GET /rentals/{id}/ticket`.
  static QrTicket? ticketFromJson(
    Map<String, dynamic> json, {
    DateTime? issuedAt,
  }) {
    final payload = ApiJson.text(json['payload']);
    final parts = payload.split('|');
    if (parts.length != 4) return null;
    final expires = ApiJson.date(json['expiresAt']) ?? DateTime.now();
    final state = ApiJson.text(json['state']).toUpperCase();
    return QrTicket(
      token: parts[1],
      signature: parts[3],
      phase: parts[2] == 'RETURN' ? QrPhase.returnItem : QrPhase.pickup,
      issuedAt: issuedAt ?? DateTime.now(),
      expiresAt: state == 'EXPIRED' && expires.isAfter(DateTime.now())
          ? DateTime.now().subtract(const Duration(seconds: 1))
          : expires,
      used: state == 'USED',
      rawPayload: payload,
    );
  }

  static RentalPeriod _period(Object? value) =>
      switch (ApiJson.text(value).toUpperCase()) {
        'HOUR' => RentalPeriod.hour,
        'WEEK' => RentalPeriod.week,
        _ => RentalPeriod.day,
      };

  Future<List<Rental>> _list(String path) => _guard(() async {
    final res = await _dio.get<List<dynamic>>(path);
    return ApiJson.list(res.data).map(rentalFromJson).toList();
  });

  Future<Rental> _required(String rentalId) async {
    final rental = await findById(rentalId);
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    return rental;
  }

  static Exception _mapError(DioException error) {
    if (ApiJson.isNetwork(error)) {
      return const RentalServiceError(ApiJson.networkMessage);
    }
    final message =
        ApiJson.errorMessage(error) ?? 'No pudimos completar la operación.';
    return switch (ApiJson.errorCode(error)) {
      'DATE_OVERLAP' => const DateOverlap(),
      'INVALID_DATE_RANGE' => const InvalidDateRange(),
      'PAYMENT_FAILED' => const PaymentFailed(),
      'PAYMENT_PROVIDER_ERROR' ||
      'CARD_PAYMENT_REQUIRED' ||
      'AMOUNT_BELOW_MINIMUM' => RentalServiceError(message),
      'INSUFFICIENT_BALANCE' => InsufficientCredit(message),
      'RENTER_PERMISSION_REQUIRED' ||
      'OWN_LISTING' ||
      'FORBIDDEN' => RentalNotAllowed(message),
      'RENTAL_NOT_FOUND' => const InvalidRentalTransition('La renta no existe'),
      _ when error.response?.statusCode == 403 => RentalNotAllowed(message),
      _ when (error.response?.statusCode ?? 0) >= 500 => RentalServiceError(
        message,
      ),
      _ => InvalidRentalTransition(message),
    };
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }
}
