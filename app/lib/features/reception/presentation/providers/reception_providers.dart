import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../../rentals/domain/rental.dart';
import '../../../rentals/domain/rental_status.dart';
import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../../../core/config/env.dart';
import '../../../../core/network/api_client.dart';
import '../../data/api_qr_validator.dart';
import '../../data/qr_validator.dart';
import '../../domain/qr_validation.dart';

/// Validador de QR de Recepción: en el servidor con la API, local en el mock.
final qrValidatorProvider = Provider<QrValidationService>((ref) {
  if (Env.useApi) return ApiQrValidator(ref.watch(dioProvider));
  return QrValidator(ref.watch(rentalRepositoryProvider));
});

/// Rentas que requieren una acción de Recepción, agrupadas por estado
/// (HU-19 a HU-21).
final receptionQueueProvider = FutureProvider<List<Rental>>((ref) async {
  final all = await ref.watch(rentalRepositoryProvider).listAll();
  const relevant = {
    RentalStatus.confirmed,
    RentalStatus.inReception,
    RentalStatus.onRent,
    RentalStatus.returned,
  };
  return all.where((r) => relevant.contains(r.status)).toList();
});

/// Acciones del módulo de Recepción (HU-18 a HU-21).
final receptionActionsProvider = Provider<ReceptionActions>(
  ReceptionActions.new,
);

class ReceptionActions {
  ReceptionActions(this._ref);

  final Ref _ref;

  String get _operator =>
      _ref.read(authControllerProvider).user?.fullName ?? 'Recepción';

  /// Valida un payload de QR escaneado para la fase de entrega (HU-18).
  Future<QrValidationResult> validatePickup(String payload) {
    return _ref.read(qrValidatorProvider).validateForPickup(payload);
  }

  /// Valida un QR de cualquier fase (entrega o devolución).
  Future<QrValidationResult> validateAny(String payload) {
    return _ref.read(qrValidatorProvider).validateAny(payload);
  }

  /// Registra la recepción del artículo del Vendedor (HU-19). Guarda quién
  /// recibió (el operador en sesión), cuándo y en qué estado.
  Future<void> receive({
    required String rentalId,
    required String itemCondition,
    String? receivedBy,
  }) async {
    await _ref
        .read(rentalRepositoryProvider)
        .receiveFromSeller(
          rentalId: rentalId,
          itemCondition: itemCondition,
          receivedBy: receivedBy ?? _operator,
        );
    _invalidate(rentalId);
  }

  /// Entrega el artículo al Rentador tras un QR escaneado con éxito
  /// (HU-20, RN-05).
  Future<void> deliver({
    required String rentalId,
    required String scannedToken,
  }) async {
    await _ref
        .read(rentalRepositoryProvider)
        .deliverToRenter(rentalId: rentalId, scannedToken: scannedToken);
    _invalidate(rentalId);
  }

  /// Registra la devolución del Rentador (HU-21): pasa a DEVUELTA.
  Future<void> registerReturn({
    required String rentalId,
    required String itemCondition,
  }) async {
    await _ref
        .read(rentalRepositoryProvider)
        .registerReturn(rentalId: rentalId, itemCondition: itemCondition);
    _invalidate(rentalId);
  }

  /// Retorna el artículo al Vendedor (HU-21): pasa a FINALIZADA.
  Future<void> returnToSeller({required String rentalId}) async {
    await _ref
        .read(rentalRepositoryProvider)
        .returnToSeller(rentalId: rentalId, handledBy: _operator);
    _invalidate(rentalId);
  }

  void _invalidate(String rentalId) {
    _ref.invalidate(rentalDetailProvider(rentalId));
    _ref.invalidate(myRentalsProvider);
    _ref.invalidate(sellerRentalsProvider);
    _ref.invalidate(receptionQueueProvider);
    _ref.invalidate(catalogResultsProvider);
  }
}
