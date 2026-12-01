import '../../rentals/domain/qr_ticket.dart';
import '../../rentals/domain/rental_repository.dart';
import '../domain/qr_validation.dart';

/// Valida el payload de un QR escaneado en Recepción (HU-18, HU-17).
///
/// Comprueba formato, firma, existencia de la transacción, fase y
/// vigencia/un-solo-uso. Devuelve [QrValid] con la renta o [QrRejected]
/// con el motivo. La firma aquí es simulada; el backend usaría
/// criptografía real (RNF-05).
class QrValidator implements QrValidationService {
  QrValidator(this._rentals);

  final RentalRepository _rentals;

  /// Fase esperada en el escaneo de entrega (HU-20).
  @override
  Future<QrValidationResult> validateForPickup(String rawPayload) {
    return _validate(rawPayload, QrPhase.pickup);
  }

  /// Fase esperada en el escaneo de devolución (HU-21).
  @override
  Future<QrValidationResult> validateForReturn(String rawPayload) {
    return _validate(rawPayload, QrPhase.returnItem);
  }

  /// Acepta el QR de cualquier fase: lo usa la pantalla de escaneo para
  /// decidir la acción según la fase del boleto.
  @override
  Future<QrValidationResult> validateAny(String rawPayload) {
    final parts = rawPayload.trim().split('|');
    final phase = parts.length == 4
        ? QrPhase.values.where((p) => p.name == parts[2]).firstOrNull
        : null;
    return _validate(rawPayload, phase ?? QrPhase.pickup);
  }

  Future<QrValidationResult> _validate(
    String rawPayload,
    QrPhase expectedPhase,
  ) async {
    final payload = rawPayload.trim();
    // Formato: SRUU|<token>|<phase>|<signature>
    final parts = payload.split('|');
    if (parts.length != 4 || parts[0] != 'SRUU') {
      return const QrRejected(QrRejectionReason.malformed);
    }

    final token = parts[1];
    final phaseName = parts[2];
    final signature = parts[3];

    final rental = await _rentals.findByQrToken(token);
    final ticket = rental?.ticket?.token == token
        ? rental?.ticket
        : rental?.returnTicket;
    if (rental == null || ticket == null) {
      return const QrRejected(QrRejectionReason.notFound);
    }

    // La firma debe coincidir con la del boleto emitido.
    if (ticket.signature != signature) {
      return const QrRejected(QrRejectionReason.badSignature);
    }

    // La fase codificada y la esperada deben coincidir (HU-17).
    if (phaseName != expectedPhase.name || ticket.phase != expectedPhase) {
      return const QrRejected(QrRejectionReason.wrongPhase);
    }

    // Vigencia y un solo uso (HU-17).
    final state = ticket.stateAt(DateTime.now());
    return switch (state) {
      QrState.used => const QrRejected(QrRejectionReason.alreadyUsed),
      QrState.expired => const QrRejected(QrRejectionReason.expired),
      QrState.valid => QrValid(rental, token: token, phase: ticket.phase),
    };
  }
}
