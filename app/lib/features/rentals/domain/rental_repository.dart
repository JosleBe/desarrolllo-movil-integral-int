import '../../catalog/domain/catalog_enums.dart';
import 'credit_balance.dart';
import 'earnings_period.dart';
import 'rental.dart';
import 'seller_earnings.dart';

/// Errores de dominio de las rentas (Épica 3).
sealed class RentalException implements Exception {
  const RentalException(this.message);
  final String message;
  @override
  String toString() => 'RentalException: $message';
}

/// El artículo ya está reservado en el lapso solicitado (RN-04, HU-13).
class DateOverlap extends RentalException {
  const DateOverlap() : super('El artículo ya está reservado en esas fechas');
}

/// El rango de fechas es inválido (fin antes del inicio, etc.).
class InvalidDateRange extends RentalException {
  const InvalidDateRange() : super('El rango de fechas no es válido');
}

/// El pago falló; se puede reintentar (HU-14).
class PaymentFailed extends RentalException {
  const PaymentFailed()
    : super('El pago no se pudo procesar. Intenta de nuevo.');
}

/// El Rentador cerró la hoja de pago sin pagar (HU-14).
class PaymentCancelled extends RentalException {
  const PaymentCancelled() : super('Pago cancelado. No se hizo ningún cargo.');
}

/// La tarjeta se aceptó pero la confirmación aún no llega del procesador.
class PaymentProcessing extends RentalException {
  const PaymentProcessing()
    : super(
        'Tu pago se está procesando. Te avisaremos cuando se confirme '
        'y tu boleto esté listo.',
      );
}

/// La operación no es válida para el estado actual de la renta.
class InvalidRentalTransition extends RentalException {
  const InvalidRentalTransition(super.message);
}

/// Unidades cobrables de un lapso según el periodo (HU-08, HU-13): horas,
/// días o semanas, redondeando hacia arriba y con mínimo 1.
int rentalUnits(RentalPeriod period, DateTime start, DateTime end) {
  final minutes = end.difference(start).inMinutes;
  if (minutes <= 0) return 1;
  final perUnit = switch (period) {
    RentalPeriod.hour => 60,
    RentalPeriod.day => 60 * 24,
    RentalPeriod.week => 60 * 24 * 7,
  };
  final units = (minutes / perUnit).ceil();
  return units < 1 ? 1 : units;
}

/// El servidor no respondió o rechazó la operación con un motivo propio.
class RentalServiceError extends RentalException {
  const RentalServiceError(super.message);
}

/// La acción no está permitida para la cuenta (HU-05).
class RentalNotAllowed extends RentalException {
  const RentalNotAllowed(super.message);
}

/// Datos para solicitar una renta (HU-13).
class RentalRequest {
  const RentalRequest({
    required this.listingId,
    required this.period,
    required this.startDate,
    required this.endDate,
    this.listingTitle,
    this.ownerId,
    this.ownerName,
    this.lateFeePerDay = 25,
    this.unitPrice,
  });

  /// Datos de la publicación (si se conocen) para que la renta quede ligada
  /// a su Vendedor real (HU-12, HU-38) y a su cargo por retraso (HU-39).
  final String? listingTitle;
  final String? ownerId;
  final String? ownerName;
  final double lateFeePerDay;

  /// Precio del periodo elegido según la publicación (HU-08). Si se omite
  /// se usa una tarifa de referencia.
  final double? unitPrice;

  final String listingId;
  final RentalPeriod period;
  final DateTime startDate;
  final DateTime endDate;
}

/// Contrato de rentas (capa domain).
abstract interface class RentalRepository {
  /// Solicita una renta en estado PENDIENTE_APROBACION (HU-13, HU-38).
  ///
  /// Valida el rango y el traslape de fechas (RN-04): si el artículo ya
  /// está reservado en ese lapso, lanza [DateOverlap].
  Future<Rental> request({
    required String renterId,
    required String renterName,
    required RentalRequest request,
  });

  /// Aprueba una solicitud de renta en PENDIENTE_APROBACION (HU-38).
  /// Habilita la renta para ser pagada por el Rentador.
  Future<Rental> approve({required String rentalId});

  /// Rechaza una solicitud de renta en PENDIENTE_APROBACION (HU-38).
  /// Permite especificar un motivo opcional de rechazo.
  Future<Rental> reject({required String rentalId, String? reason});

  /// Paga una renta en estado APROBADA (HU-14, HU-38). Simula la pasarela: si
  /// [forceSuccess] es false, falla con [PaymentFailed] para probar el
  /// reintento. Con éxito, transiciona PAGADA → CONFIRMADA y genera el
  /// boleto con QR (HU-15).
  Future<Rental> pay({
    required String rentalId,
    bool forceSuccess = true,
    double useCredit = 0,
  });

  /// Cancela una renta no pagada (HU-16). Libera la reserva.
  Future<Rental> cancel({required String rentalId});

  /// Cancela una renta pagada desde el Vendedor, acreditando saldo al
  /// Rentador, registrando el movimiento e invalidando el QR (HU-40).
  Future<Rental> cancelBySeller({
    required String rentalId,
    required double creditAmount,
    String? reason,
  });

  /// Saldo de crédito y movimientos de un usuario (HU-40).
  Future<CreditBalance> getCreditBalance(String userId);

  /// Rentas del rentador dado.
  Future<List<Rental>> listForRenter(String renterId);

  /// Historial de pagos realizados por un rentador (HU-36).
  /// Devuelve la lista de rentas pagadas ordenadas del más reciente al más antiguo.
  Future<List<Rental>> listPaymentHistory(String renterId);

  /// Rentas de los artículos de un vendedor (HU-12).
  Future<List<Rental>> listForSeller(String ownerId);

  /// Todas las rentas del sistema (métricas del Administrador, HU-47).
  Future<List<Rental>> listAll();

  /// Calcula los ingresos agregados del Vendedor por periodo y artículo (HU-37).
  Future<SellerEarnings> getSellerEarnings({
    required String ownerId,
    EarningsPeriod period = EarningsPeriod.all,
    String? listingId,
  });

  /// Devuelve una renta por id.
  Future<Rental?> findById(String rentalId);

  // --- Recepción (Épica 4) ---------------------------------------------

  /// Busca la renta asociada a un token de QR, o `null` si no existe.
  Future<Rental?> findByQrToken(String token);

  /// Registra la recepción del artículo entregado por el Vendedor (HU-19):
  /// transiciona CONFIRMADA → EN RECEPCIÓN y guarda el estado del artículo
  /// y el responsable.
  Future<Rental> receiveFromSeller({
    required String rentalId,
    required String itemCondition,
    required String receivedBy,
  });

  /// Registra la entrega del artículo al Rentador (HU-20, RN-05):
  /// transiciona EN RECEPCION → ENTREGADA → EN RENTA. Exige el token del QR
  /// escaneado con éxito ([scannedToken]); sin él no hay entrega. Invalida
  /// el QR de entrega y emite el QR de devolución (HU-17).
  Future<Rental> deliverToRenter({
    required String rentalId,
    required String scannedToken,
  });

  /// Registra la devolución del Rentador en Recepción (HU-21):
  /// EN RENTA → DEVUELTA. Calcula el cargo por retraso (HU-39) e invalida
  /// el QR de devolución.
  Future<Rental> registerReturn({
    required String rentalId,
    required String itemCondition,
    DateTime? returnedAt,
    double? dailyLateFee,
  });

  /// Registra el retorno del artículo al Vendedor (HU-21):
  /// DEVUELTA → FINALIZADA.
  Future<Rental> returnToSeller({
    required String rentalId,
    required String handledBy,
  });

  /// Marca la renta en estado INCIDENCIA al reportarse un problema (HU-22)
  /// y avisa a los involucrados.
  Future<Rental> markIncidence({required String rentalId, String? reason});

  /// Rechaza las solicitudes sin pagar de una publicación que dejó de estar
  /// disponible y avisa a cada Rentador (HU-13).
  Future<List<Rental>> rejectPendingForListing({
    required String listingId,
    required String reason,
  });

  /// Ids de publicaciones ocupadas en el lapso dado (HU-11).
  Future<Set<String>> busyListingIds({
    required DateTime from,
    required DateTime to,
  });

  /// La publicación tiene rentas activas o pendientes (HU-07, RN-04).
  Future<bool> hasBlockingRentals(String listingId);

  /// El usuario participa en rentas aún abiertas (HU-31).
  Future<bool> hasOpenRentalsForUser(String userId);
}
