import 'package:dio/dio.dart';

import '../../../core/network/api_json.dart';
import '../../rentals/data/api_rental_repository.dart';
import '../../rentals/domain/qr_ticket.dart';
import '../../rentals/domain/rental.dart';
import '../domain/qr_validation.dart';

/// Validación del QR en el servidor (HU-17, HU-18): formato, firma
/// criptográfica, fase, vigencia y un solo uso. Devuelve la renta para que
/// Recepción vea artículo, Rentador y Vendedor.
class ApiQrValidator implements QrValidationService {
  ApiQrValidator(this._dio);

  final Dio _dio;

  @override
  Future<QrValidationResult> validateForPickup(String rawPayload) =>
      _validate(rawPayload, QrPhase.pickup);

  @override
  Future<QrValidationResult> validateForReturn(String rawPayload) =>
      _validate(rawPayload, QrPhase.returnItem);

  @override
  Future<QrValidationResult> validateAny(String rawPayload) =>
      _validate(rawPayload, null);

  Future<QrValidationResult> _validate(
    String rawPayload,
    QrPhase? expected,
  ) async {
    final payload = rawPayload.trim();
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/reception/qr/validate',
        data: {'payload': payload},
      );
      final json = res.data!;
      final phase = ApiJson.text(json['phase']) == 'RETURN'
          ? QrPhase.returnItem
          : QrPhase.pickup;
      if (expected != null && phase != expected) {
        return const QrRejected(QrRejectionReason.wrongPhase);
      }
      final detail = await _dio.get<Map<String, dynamic>>(
        '/rentals/${json['rentalId']}',
      );
      final Rental rental = ApiRentalRepository.rentalFromJson(detail.data!);
      // El token que habilita la entrega es el payload firmado completo.
      return QrValid(rental, token: payload, phase: phase);
    } on DioException catch (e) {
      final reason = switch (ApiJson.errorCode(e)) {
        'QR_MALFORMED' => QrRejectionReason.malformed,
        'QR_NOT_FOUND' => QrRejectionReason.notFound,
        'QR_BAD_SIGNATURE' => QrRejectionReason.badSignature,
        'QR_WRONG_PHASE' || 'QR_OTHER_RENTAL' => QrRejectionReason.wrongPhase,
        'QR_EXPIRED' => QrRejectionReason.expired,
        'QR_ALREADY_USED' => QrRejectionReason.alreadyUsed,
        _ => null,
      };
      if (reason != null) return QrRejected(reason);
      rethrow;
    }
  }
}
