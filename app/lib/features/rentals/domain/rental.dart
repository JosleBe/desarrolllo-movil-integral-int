import '../../catalog/domain/catalog_enums.dart';
import 'payment.dart';
import 'qr_ticket.dart';
import 'rental_status.dart';

/// Renta de un artículo a lo largo de su ciclo de vida (Épica 3).
///
/// Modelo de dominio puro. Reúne el artículo rentado, las partes
/// (rentador y vendedor), el periodo/fechas, el monto, y —según avanza el
/// flujo— el pago (HU-14) y el boleto con QR (HU-15).
class Rental {
  const Rental({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.renterId,
    required this.renterName,
    required this.ownerId,
    required this.ownerName,
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.amount,
    required this.status,
    this.payment,
    this.ticket,
    this.itemConditionNote,
    this.receivedBy,
    this.rejectionReason,
    this.returnedAt,
    this.lateFee = 0,
    this.creditApplied = 0,
    this.qrInvalidated = false,
  });

  final String id;

  final String listingId;
  final String listingTitle;

  final String renterId;
  final String renterName;

  final String ownerId;
  final String ownerName;

  /// Periodo de renta elegido (hora/día/semana) y fechas del lapso.
  final RentalPeriod period;
  final DateTime startDate;
  final DateTime endDate;

  /// Monto total de la renta en MXN.
  final double amount;

  final RentalStatus status;

  /// Pago asociado, presente desde el estado PAGADA (HU-14).
  final Payment? payment;

  /// Boleto con QR, presente tras CONFIRMADA (HU-15).
  final QrTicket? ticket;

  /// Estado del artículo anotado en Recepción (HU-19/21).
  final String? itemConditionNote;

  /// Responsable que registró la recepción (HU-19).
  final String? receivedBy;

  /// Motivo de rechazo indicado por el Vendedor si fue rechazada (HU-38).
  final String? rejectionReason;

  final DateTime? returnedAt;
  final double lateFee;
  final double creditApplied;
  final bool qrInvalidated;

  DateTime get dueAt => endDate;

  bool get isReturned => status == RentalStatus.finished;

  bool get hasLateFee => lateFee > 0;

  bool get isQrInvalidated => qrInvalidated || ticket?.used == true;

  Set<String> get participantIds => {renterId, ownerId};

  bool get isPendingApproval => status == RentalStatus.pendingApproval;
  bool get isApproved => status == RentalStatus.approved;
  bool get isRejected => status == RentalStatus.rejected;
  bool get isRequested => status == RentalStatus.requested;
  bool get isConfirmed => status == RentalStatus.confirmed;

  /// Se puede cancelar solo mientras no se haya pagado (HU-16).
  bool get canCancel =>
      status == RentalStatus.pendingApproval ||
      status == RentalStatus.approved ||
      status == RentalStatus.requested;

  /// El pago solo se habilita después de la aprobación (HU-38, HU-14).
  bool get canPay =>
      status == RentalStatus.approved || status == RentalStatus.requested;

  Rental copyWith({
    RentalStatus? status,
    Payment? payment,
    QrTicket? ticket,
    String? itemConditionNote,
    String? receivedBy,
    String? rejectionReason,
    DateTime? returnedAt,
    double? lateFee,
    double? creditApplied,
    bool? qrInvalidated,
  }) {
    return Rental(
      id: id,
      listingId: listingId,
      listingTitle: listingTitle,
      renterId: renterId,
      renterName: renterName,
      ownerId: ownerId,
      ownerName: ownerName,
      period: period,
      startDate: startDate,
      endDate: endDate,
      amount: amount,
      status: status ?? this.status,
      payment: payment ?? this.payment,
      ticket: ticket ?? this.ticket,
      itemConditionNote: itemConditionNote ?? this.itemConditionNote,
      receivedBy: receivedBy ?? this.receivedBy,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      returnedAt: returnedAt ?? this.returnedAt,
      lateFee: lateFee ?? this.lateFee,
      creditApplied: creditApplied ?? this.creditApplied,
      qrInvalidated: qrInvalidated ?? this.qrInvalidated,
    );
  }
}
