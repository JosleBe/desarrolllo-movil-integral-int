import '../../auth/domain/account.dart';
import '../../catalog/domain/catalog_enums.dart';
import '../domain/credit_balance.dart';
import '../domain/earnings_period.dart';
import '../domain/late_fee.dart';
import '../domain/notification_service.dart';
import '../domain/payment.dart';
import '../domain/qr_ticket.dart';
import '../domain/rental.dart';
import '../domain/rental_repository.dart';
import '../domain/rental_status.dart';
import '../domain/seller_earnings.dart';

/// Implementación en memoria de [RentalRepository] para trabajar sin backend.
class MockRentalRepository implements RentalRepository {
  MockRentalRepository({NotificationService? notificationService})
    : _notificationService =
          notificationService ?? const MockNotificationService() {
    _seed();
  }

  static const _delay = Duration(milliseconds: 400);
  final NotificationService _notificationService;

  /// Estados que ocupan el artículo y por tanto cuentan para el traslape.
  static const _blockingStates = {
    RentalStatus.pendingApproval,
    RentalStatus.approved,
    RentalStatus.requested,
    RentalStatus.paid,
    RentalStatus.confirmed,
    RentalStatus.inReception,
    RentalStatus.delivered,
    RentalStatus.onRent,
  };

  /// Estados en los que el artículo está apartado o rentado; marcan la
  /// publicación como no disponible (HU-11).
  static const _occupyingStates = {
    RentalStatus.paid,
    RentalStatus.confirmed,
    RentalStatus.inReception,
    RentalStatus.delivered,
    RentalStatus.onRent,
  };

  /// Estados en los que el Vendedor aún puede cancelar: pagada y antes de
  /// entregar el artículo al Rentador (HU-40).
  static const _cancellableBySeller = {
    RentalStatus.paid,
    RentalStatus.confirmed,
    RentalStatus.inReception,
  };

  final Map<String, Rental> _rentals = {};
  final Map<String, CreditBalance> _balances = {};
  int _idCounter = 0;
  int _tokenCounter = 0;
  int _movementCounter = 0;

  void _seed() {
    final now = DateTime.now();
    // 1. Renta en curso
    final paidAt1 = now.subtract(const Duration(days: 2));
    final r1 = Rental(
      id: _nextId(),
      listingId: 'l-0',
      listingTitle: 'Calculadora científica Casio fx-991',
      renterId: 'u-carlos',
      renterName: 'Carlos R.',
      ownerId: 'u-demo',
      ownerName: 'Usuario Demo',
      period: RentalPeriod.day,
      startDate: now.subtract(const Duration(days: 1)),
      endDate: now.add(const Duration(days: 2)),
      amount: 75,
      status: RentalStatus.onRent,
      payment: Payment(reference: 'PAY-DEMO-001', amount: 75, paidAt: paidAt1),
    );
    _rentals[r1.id] = r1;

    // 2. Renta CONFIRMADA con boleto QR válido
    final paidAt2 = now.subtract(const Duration(hours: 5));
    final confirmed = Rental(
      id: _nextId(),
      listingId: 'l-3',
      listingTitle: 'Multímetro digital',
      renterId: 'u-maria',
      renterName: 'María G.',
      ownerId: 'u-pedro',
      ownerName: 'Pedro S.',
      period: RentalPeriod.day,
      startDate: now.add(const Duration(days: 2)),
      endDate: now.add(const Duration(days: 5)),
      amount: 120,
      status: RentalStatus.confirmed,
      payment: Payment(reference: 'PAY-DEMO-002', amount: 120, paidAt: paidAt2),
    );
    final ticket = _generateTicket(confirmed);
    _rentals[confirmed.id] = confirmed.copyWith(ticket: ticket);
    seedPickupPayload = ticket.payload;

    // 3. Renta en PENDIENTE_APROBACION para probar HU-38
    final pending = Rental(
      id: _nextId(),
      listingId: 'l-1',
      listingTitle: 'Estuche de dibujo técnico',
      renterId: 'u-demo',
      renterName: 'Usuario Demo',
      ownerId: 'u-laura',
      ownerName: 'Laura M.',
      period: RentalPeriod.day,
      startDate: now.add(const Duration(days: 1)),
      endDate: now.add(const Duration(days: 2)),
      amount: 40,
      status: RentalStatus.pendingApproval,
    );
    _rentals[pending.id] = pending;

    // 4. Renta finalizada pendiente de reseña (HU-43).
    final finished = Rental(
      id: _nextId(),
      listingId: 'l-1',
      listingTitle: 'Estuche de dibujo técnico',
      renterId: 'u-demo',
      renterName: 'Usuario Demo',
      ownerId: 'u-laura',
      ownerName: 'Laura M.',
      period: RentalPeriod.day,
      startDate: now.subtract(const Duration(days: 10)),
      endDate: now.subtract(const Duration(days: 8)),
      amount: 40,
      status: RentalStatus.finished,
      payment: Payment(
        reference: 'PAY-DEMO-004',
        amount: 40,
        paidAt: now.subtract(const Duration(days: 10)),
      ),
    );
    _rentals[finished.id] = finished;
  }

  String seedPickupPayload = '';

  String _nextId() => 'r-${_idCounter++}';

  @override
  Future<Rental> request({
    required String renterId,
    required String renterName,
    required RentalRequest request,
  }) async {
    await Future<void>.delayed(_delay);

    if (!request.endDate.isAfter(request.startDate)) {
      throw const InvalidDateRange();
    }

    final overlaps = _rentals.values.any(
      (r) =>
          r.listingId == request.listingId &&
          _blockingStates.contains(r.status) &&
          _datesOverlap(
            r.startDate,
            r.endDate,
            request.startDate,
            request.endDate,
          ),
    );
    if (overlaps) throw const DateOverlap();

    final amount = _priceFor(request);
    final rental = Rental(
      id: _nextId(),
      listingId: request.listingId,
      listingTitle: request.listingTitle ?? _titleFor(request.listingId),
      renterId: renterId,
      renterName: renterName,
      ownerId: request.ownerId ?? 'u-demo',
      ownerName: request.ownerName ?? 'Usuario Demo',
      period: request.period,
      startDate: request.startDate,
      endDate: request.endDate,
      amount: amount,
      status: RentalStatus.pendingApproval,
      lateFeePerDay: request.lateFeePerDay,
      history: [
        RentalEvent(
          status: RentalStatus.pendingApproval,
          at: DateTime.now(),
          actor: renterName,
        ),
      ],
    );
    _rentals[rental.id] = rental;
    await _notificationService.notifyUser(
      userId: rental.ownerId,
      rental: rental,
      title: 'Nueva solicitud de renta',
      message: '$renterName quiere rentar "${rental.listingTitle}".',
      type: NotificationType.rental,
    );
    return rental;
  }

  @override
  Future<Rental> approve({required String rentalId}) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (rental.status != RentalStatus.pendingApproval &&
        rental.status != RentalStatus.requested) {
      throw const InvalidRentalTransition(
        'Solo se pueden aprobar solicitudes pendientes',
      );
    }
    final approved = _move(rental, RentalStatus.approved, actor: 'Vendedor');
    _rentals[rentalId] = approved;
    await _notificationService.notifyStatus(
      rental: approved,
      message:
          'Tu solicitud para "${approved.listingTitle}" fue aprobada. Ya puedes realizar el pago.',
      type: NotificationType.approved,
    );
    return approved;
  }

  @override
  Future<Rental> reject({required String rentalId, String? reason}) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (rental.status != RentalStatus.pendingApproval &&
        rental.status != RentalStatus.requested) {
      throw const InvalidRentalTransition(
        'Solo se pueden rechazar solicitudes pendientes',
      );
    }
    final rejected = _move(
      rental,
      RentalStatus.rejected,
      actor: 'Vendedor',
      note: reason,
    ).copyWith(rejectionReason: reason);
    _rentals[rentalId] = rejected;
    await _notificationService.notifyStatus(
      rental: rejected,
      message:
          'Tu solicitud para "${rejected.listingTitle}" fue rechazada'
          '${reason != null && reason.isNotEmpty ? ": $reason" : "."}',
      type: NotificationType.rejected,
    );
    return rejected;
  }

  @override
  Future<Rental> pay({
    required String rentalId,
    bool forceSuccess = true,
    double useCredit = 0,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (!rental.canPay) {
      throw const InvalidRentalTransition(
        'La solicitud debe ser aprobada por el Vendedor antes del pago',
      );
    }
    if (!forceSuccess) {
      throw const PaymentFailed();
    }

    final requestedCredit = useCredit < 0 ? 0.0 : useCredit;
    final available =
        _balances[rental.renterId]?.availableFor(requestedCredit) ?? 0;
    if (available + 0.005 < requestedCredit) {
      throw const InsufficientCredit('Saldo insuficiente para este pago');
    }
    final applied = requestedCredit > rental.amount
        ? rental.amount
        : requestedCredit;
    if (applied > 0) {
      _applyDebit(
        userId: rental.renterId,
        amount: applied,
        reason: 'Pago de "${rental.listingTitle}" con saldo',
        rentalId: rental.id,
      );
    }

    final payment = Payment(
      reference: 'PAY-${DateTime.now().millisecondsSinceEpoch}',
      amount: rental.amount,
      paidAt: DateTime.now(),
      creditApplied: applied,
    );
    // Pago exitoso: PAGADA y, al emitirse el boleto, CONFIRMADA (HU-14/15).
    final paid = _move(
      rental,
      RentalStatus.paid,
      actor: rental.renterName,
      note: 'Ref. ${payment.reference}',
    ).copyWith(payment: payment, creditApplied: applied);
    final ticket = _generateTicket(paid);
    final confirmed = _move(
      paid,
      RentalStatus.confirmed,
      actor: 'Sistema',
      note: 'Boleto QR emitido',
    ).copyWith(ticket: ticket);
    _rentals[rentalId] = confirmed;
    await _notificationService.notifyPayment(rental: confirmed);
    return confirmed;
  }

  @override
  Future<Rental> cancel({required String rentalId}) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (!rental.canCancel) {
      throw const InvalidRentalTransition(
        'Solo puedes cancelar una solicitud no pagada',
      );
    }
    final cancelled = _move(rental, RentalStatus.cancelled, actor: 'Rentador');
    _rentals[rentalId] = cancelled;
    await _notificationService.notifyUser(
      userId: cancelled.ownerId,
      rental: cancelled,
      title: 'Solicitud cancelada',
      message:
          '${cancelled.renterName} canceló su solicitud de '
          '"${cancelled.listingTitle}".',
      type: NotificationType.rental,
    );
    return cancelled;
  }

  @override
  Future<Rental> cancelBySeller({
    required String rentalId,
    required double creditAmount,
    String? reason,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    // Solo antes de la entrega: una vez que el Rentador tiene el artículo
    // ya no aplica la cancelación con saldo a favor (HU-40).
    if (!_cancellableBySeller.contains(rental.status)) {
      throw const InvalidRentalTransition('Esta renta ya no puede cancelarse');
    }
    if (rental.payment == null) {
      throw const InvalidRentalTransition(
        'Solo se acredita una renta cancelada que ya fue pagada',
      );
    }
    if (creditAmount <= 0) {
      throw const InvalidRentalTransition('El crédito debe ser mayor a cero');
    }

    final ticket = rental.ticket;
    final cancelled =
        _move(
          rental,
          RentalStatus.cancelled,
          actor: 'Vendedor',
          note: reason,
        ).copyWith(
          ticket: ticket?.copyWith(used: true),
          creditApplied: creditAmount,
          qrInvalidated: true,
        );
    _rentals[rentalId] = cancelled;
    _applyCredit(
      userId: rental.renterId,
      amount: creditAmount,
      reason:
          'Cancelación del vendedor${reason != null && reason.isNotEmpty ? ': $reason' : ''}',
      rentalId: rental.id,
    );
    await _notificationService.notifyCredit(
      rental: cancelled,
      amount: creditAmount,
    );
    return cancelled;
  }

  @override
  Future<CreditBalance> getCreditBalance(String userId) async {
    await Future<void>.delayed(_delay);
    return _balances[userId] ?? const CreditBalance();
  }

  @override
  Future<List<Rental>> listForRenter(String renterId) async {
    await Future<void>.delayed(_delay);
    return _rentals.values.where((r) => r.renterId == renterId).toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<List<Rental>> listPaymentHistory(String renterId) async {
    await Future<void>.delayed(_delay);
    return _rentals.values
        .where((r) => r.renterId == renterId && r.payment != null)
        .toList()
      ..sort((a, b) => b.payment!.paidAt.compareTo(a.payment!.paidAt));
  }

  @override
  Future<List<Rental>> listForSeller(String ownerId) async {
    await Future<void>.delayed(_delay);
    return _rentals.values.where((r) => r.ownerId == ownerId).toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<List<Rental>> listAll() async {
    await Future<void>.delayed(_delay);
    return _rentals.values.toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  @override
  Future<SellerEarnings> getSellerEarnings({
    required String ownerId,
    EarningsPeriod period = EarningsPeriod.all,
    String? listingId,
  }) async {
    await Future<void>.delayed(_delay);

    final now = DateTime.now();
    DateTime? startDateLimit;
    switch (period) {
      case EarningsPeriod.week:
        startDateLimit = now.subtract(const Duration(days: 7));
        break;
      case EarningsPeriod.month:
        startDateLimit = now.subtract(const Duration(days: 30));
        break;
      case EarningsPeriod.year:
        startDateLimit = now.subtract(const Duration(days: 365));
        break;
      case EarningsPeriod.all:
        startDateLimit = null;
        break;
    }

    final sellerPaidRentals = _rentals.values.where((r) {
      if (r.ownerId != ownerId || r.payment == null) return false;
      // Una renta cancelada se reembolsó como saldo: no es ingreso (HU-40).
      if (r.status == RentalStatus.cancelled) return false;
      if (listingId != null &&
          listingId.isNotEmpty &&
          r.listingId != listingId) {
        return false;
      }
      if (startDateLimit != null &&
          r.payment!.paidAt.isBefore(startDateLimit)) {
        return false;
      }
      return true;
    }).toList();

    double totalEarnings = 0.0;
    final Map<String, ListingEarningsBuilder> byListingMap = {};
    final List<EarningsDataPoint> chartPoints = [];

    for (final r in sellerPaidRentals) {
      final amount = r.payment!.amount;
      totalEarnings += amount;

      final builder = byListingMap.putIfAbsent(
        r.listingId,
        () => ListingEarningsBuilder(r.listingId, r.listingTitle),
      );
      builder.totalAmount += amount;
      builder.count += 1;

      chartPoints.add(
        EarningsDataPoint(
          label: '${r.payment!.paidAt.day}/${r.payment!.paidAt.month}',
          amount: amount,
          date: r.payment!.paidAt,
        ),
      );
    }

    chartPoints.sort((a, b) => a.date.compareTo(b.date));

    final byListingList =
        byListingMap.values
            .map(
              (b) => ListingEarnings(
                listingId: b.listingId,
                listingTitle: b.listingTitle,
                totalAmount: b.totalAmount,
                completedRentalsCount: b.count,
              ),
            )
            .toList()
          ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return SellerEarnings(
      ownerId: ownerId,
      period: period,
      totalEarnings: totalEarnings,
      totalRentalsCount: sellerPaidRentals.length,
      byListing: byListingList,
      chartPoints: chartPoints,
      selectedListingId: listingId,
    );
  }

  @override
  Future<Rental?> findById(String rentalId) async {
    await Future<void>.delayed(_delay);
    return _rentals[rentalId];
  }

  @override
  Future<Rental?> findByQrToken(String token) async {
    await Future<void>.delayed(_delay);
    for (final rental in _rentals.values) {
      if (rental.ticket?.token == token ||
          rental.returnTicket?.token == token) {
        return rental;
      }
    }
    return null;
  }

  @override
  Future<Rental> receiveFromSeller({
    required String rentalId,
    required String itemCondition,
    required String receivedBy,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (rental.status != RentalStatus.confirmed) {
      throw const InvalidRentalTransition(
        'La renta debe estar confirmada para recibirse',
      );
    }
    final updated =
        _move(
          rental,
          RentalStatus.inReception,
          actor: receivedBy,
          note: itemCondition,
        ).copyWith(
          itemConditionNote: itemCondition,
          receivedBy: receivedBy,
          receivedAt: DateTime.now(),
        );
    _rentals[rentalId] = updated;
    return updated;
  }

  @override
  Future<Rental> deliverToRenter({
    required String rentalId,
    required String scannedToken,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    final ticket = rental.ticket;
    // RN-05: solo con el QR de entrega escaneado y vigente.
    if (ticket == null ||
        ticket.token != scannedToken ||
        !ticket.isValidAt(DateTime.now())) {
      throw const InvalidRentalTransition(
        'Se requiere escanear un QR válido para entregar el artículo',
      );
    }
    if (rental.status != RentalStatus.inReception) {
      throw const InvalidRentalTransition(
        'El artículo debe estar en recepción para entregarse',
      );
    }
    final delivered = _move(rental, RentalStatus.delivered, actor: 'Recepción');
    final onRent = _move(delivered, RentalStatus.onRent, actor: 'Sistema');
    final updated = onRent.copyWith(
      ticket: ticket.copyWith(used: true),
      qrInvalidated: true,
      returnTicket: _generateTicket(rental, phase: QrPhase.returnItem),
    );
    _rentals[rentalId] = updated;
    await _notificationService.notifyStatus(
      rental: updated,
      message:
          'Recibiste "${updated.listingTitle}". Devuélvelo antes del '
          '${_fmt(updated.dueAt)} con tu QR de devolución.',
      type: NotificationType.rental,
    );
    return updated;
  }

  @override
  Future<Rental> registerReturn({
    required String rentalId,
    required String itemCondition,
    DateTime? returnedAt,
    double? dailyLateFee,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (rental.status != RentalStatus.onRent) {
      throw const InvalidRentalTransition(
        'La renta debe estar en curso para registrar la devolución',
      );
    }

    final returnDate = returnedAt ?? DateTime.now();
    final fee = LateFeeCalculator.calculate(
      dueAt: rental.dueAt,
      returnedAt: returnDate,
      dailyFee: dailyLateFee ?? rental.lateFeePerDay,
    );
    final available = _balances[rental.renterId]?.balance ?? 0;
    final applied = fee > 0 && available > 0
        ? (available > fee ? fee : available)
        : 0.0;
    if (applied > 0) {
      _applyDebit(
        userId: rental.renterId,
        amount: applied,
        reason: 'Cargo por retraso de "${rental.listingTitle}"',
        rentalId: rental.id,
      );
    }

    final updated =
        _move(
          rental,
          RentalStatus.returned,
          actor: 'Recepción',
          note: itemCondition,
          at: returnDate,
        ).copyWith(
          itemConditionNote: itemCondition,
          returnedAt: returnDate,
          lateFee: fee,
          creditApplied: applied,
          returnTicket: rental.returnTicket?.copyWith(used: true),
        );
    _rentals[rentalId] = updated;
    await _notificationService.notifyReturn(rental: updated, lateFee: fee);
    if (fee > 0) {
      await _notificationService.notifyStatus(
        rental: updated,
        message:
            'Tu devolución de "${updated.listingTitle}" generó un cargo '
            'por retraso de \$${fee.toStringAsFixed(2)}.',
        type: NotificationType.lateFee,
      );
    }
    return updated;
  }

  @override
  Future<Rental> returnToSeller({
    required String rentalId,
    required String handledBy,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    if (rental.status != RentalStatus.returned) {
      throw const InvalidRentalTransition(
        'El artículo debe estar devuelto para retornarlo al Vendedor',
      );
    }
    final finished = _move(
      rental,
      RentalStatus.finished,
      actor: handledBy,
      note: 'Retornado al Vendedor',
    );
    _rentals[rentalId] = finished;
    await _notificationService.notifyUser(
      userId: finished.ownerId,
      rental: finished,
      title: 'Artículo retornado',
      message:
          'Recoge "${finished.listingTitle}" en Recepción. Renta finalizada.',
      type: NotificationType.returned,
    );
    return finished;
  }

  @override
  Future<List<Rental>> rejectPendingForListing({
    required String listingId,
    required String reason,
  }) async {
    final affected = _rentals.values
        .where(
          (r) =>
              r.listingId == listingId &&
              (r.status == RentalStatus.pendingApproval ||
                  r.status == RentalStatus.approved ||
                  r.status == RentalStatus.requested),
        )
        .toList();
    final result = <Rental>[];
    for (final rental in affected) {
      final rejected = _move(
        rental,
        RentalStatus.rejected,
        actor: 'Sistema',
        note: reason,
      ).copyWith(rejectionReason: reason);
      _rentals[rental.id] = rejected;
      result.add(rejected);
      await _notificationService.notifyStatus(
        rental: rejected,
        message:
            'Tu solicitud para "${rejected.listingTitle}" fue rechazada: '
            '$reason',
        type: NotificationType.rejected,
      );
    }
    return result;
  }

  @override
  Future<Set<String>> busyListingIds({
    required DateTime from,
    required DateTime to,
  }) async {
    return _rentals.values
        .where(
          (r) =>
              _occupyingStates.contains(r.status) &&
              _datesOverlap(r.startDate, r.endDate, from, to),
        )
        .map((r) => r.listingId)
        .toSet();
  }

  @override
  Future<bool> hasBlockingRentals(String listingId) async {
    return _rentals.values.any(
      (r) => r.listingId == listingId && _blockingStates.contains(r.status),
    );
  }

  @override
  Future<bool> hasOpenRentalsForUser(String userId) async {
    return _rentals.values.any(
      (r) =>
          r.participantIds.contains(userId) &&
          (_blockingStates.contains(r.status) ||
              r.status == RentalStatus.returned ||
              r.status == RentalStatus.incident),
    );
  }

  @override
  Future<Rental> markIncidence({
    required String rentalId,
    String? reason,
  }) async {
    await Future<void>.delayed(_delay);
    final rental = _rentals[rentalId];
    if (rental == null) {
      throw const InvalidRentalTransition('La renta no existe');
    }
    final updated = _move(
      rental,
      RentalStatus.incident,
      actor: 'Reporte',
      note: reason,
    );
    _rentals[rentalId] = updated;
    // Aviso a los involucrados (HU-22).
    for (final userId in updated.participantIds) {
      await _notificationService.notifyUser(
        userId: userId,
        rental: updated,
        title: 'Incidencia reportada',
        message:
            'Se reportó una incidencia en "${updated.listingTitle}"'
            '${reason == null || reason.isEmpty ? '.' : ': $reason'}',
        type: NotificationType.rental,
      );
    }
    return updated;
  }

  void _applyCredit({
    required String userId,
    required double amount,
    required String reason,
    required String rentalId,
  }) {
    final current = _balances[userId] ?? const CreditBalance();
    _balances[userId] = current.credit(
      id: 'mov-${_movementCounter++}',
      amount: amount,
      reason: reason,
      createdAt: DateTime.now(),
      rentalId: rentalId,
    );
  }

  void _applyDebit({
    required String userId,
    required double amount,
    required String reason,
    required String rentalId,
  }) {
    final current = _balances[userId] ?? const CreditBalance();
    _balances[userId] = current.debit(
      id: 'mov-${_movementCounter++}',
      amount: amount,
      reason: reason,
      createdAt: DateTime.now(),
      rentalId: rentalId,
    );
  }

  QrTicket _generateTicket(Rental rental, {QrPhase phase = QrPhase.pickup}) {
    final token =
        'QR-${rental.id}-${_tokenCounter++}-'
        '${DateTime.now().microsecondsSinceEpoch}';
    final signature = token.hashCode.toRadixString(16);
    return QrTicket(
      token: token,
      signature: signature,
      phase: phase,
      issuedAt: DateTime.now(),
      // El de devolución vale hasta 7 días después del vencimiento para
      // poder registrar devoluciones tardías (HU-39).
      expiresAt: phase == QrPhase.pickup
          ? rental.endDate
          : rental.endDate.add(const Duration(days: 7)),
    );
  }

  /// Aplica una transición y la agrega al historial de la renta.
  Rental _move(
    Rental rental,
    RentalStatus status, {
    String? actor,
    String? note,
    DateTime? at,
  }) {
    return rental.copyWith(
      status: status,
      history: [
        ...rental.history,
        RentalEvent(
          status: status,
          at: at ?? DateTime.now(),
          actor: actor,
          note: note,
        ),
      ],
    );
  }

  static String _fmt(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  bool _datesOverlap(
    DateTime aStart,
    DateTime aEnd,
    DateTime bStart,
    DateTime bEnd,
  ) {
    return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
  }

  double _priceFor(RentalRequest request) {
    final units = rentalUnits(
      request.period,
      request.startDate,
      request.endDate,
    );
    final unit =
        request.unitPrice ??
        switch (request.period) {
          RentalPeriod.hour => 30.0,
          RentalPeriod.day => 25.0,
          RentalPeriod.week => 120.0,
        };
    return unit * units;
  }

  String _titleFor(String listingId) => 'Artículo $listingId';
}

class ListingEarningsBuilder {
  ListingEarningsBuilder(this.listingId, this.listingTitle);
  final String listingId;
  final String listingTitle;
  double totalAmount = 0.0;
  int count = 0;
}
