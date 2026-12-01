import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../admin/domain/audit_entry.dart';
import '../../../admin/presentation/providers/admin_providers.dart';
import '../../../auth/presentation/providers/account_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../catalog/domain/listing.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../domain/credit_balance.dart';
import '../../domain/rental.dart';
import '../../domain/rental_repository.dart';
import 'rentals_providers.dart';

/// Orquesta las acciones del Rentador y Vendedor sobre las rentas
/// (HU-13/14/16/38/40). Valida permisos (HU-05), registra los movimientos
/// de saldo en la bitácora (HU-40) e invalida los listados para refrescar
/// la UI, incluida la disponibilidad del catálogo (HU-11).
final rentalActionsProvider = Provider<RentalActions>(RentalActions.new);

class RentalActions {
  RentalActions(this._ref);

  final Ref _ref;

  RentalRepository get _repo => _ref.read(rentalRepositoryProvider);

  void _refresh([String? rentalId]) {
    _ref.invalidate(myRentalsProvider);
    _ref.invalidate(sellerRentalsProvider);
    _ref.invalidate(paymentHistoryProvider);
    _ref.invalidate(sellerEarningsProvider);
    _ref.invalidate(creditBalanceProvider);
    _ref.invalidate(notificationsProvider);
    _ref.invalidate(catalogResultsProvider);
    if (rentalId != null) _ref.invalidate(rentalDetailProvider(rentalId));
  }

  /// Valida si la cuenta puede solicitar [listing] (HU-05, HU-13).
  /// Devuelve el motivo si no puede, o `null` si sí.
  String? denyReason(Listing listing) {
    final user = _ref.read(authControllerProvider).user;
    if (user == null) return 'Inicia sesión para rentar';
    if (!user.permissions.renter) {
      return 'Necesitas el permiso de Rentador activo para rentar';
    }
    if (listing.ownerId == user.id) return 'Es tu propia publicación';
    if (!listing.isRentable) return 'El artículo no está disponible';
    return null;
  }

  /// Solicita una renta en PENDIENTE_APROBACION (HU-13, HU-38).
  Future<Rental> request(RentalRequest request, {Listing? listing}) async {
    final user = _ref.read(authControllerProvider).user!;
    if (!user.permissions.renter) {
      throw const RentalNotAllowed(
        'Necesitas el permiso de Rentador activo para rentar',
      );
    }
    if (listing != null) {
      final reason = denyReason(listing);
      if (reason != null) throw RentalNotAllowed(reason);
    }
    final rental = await _repo.request(
      renterId: user.id,
      renterName: user.fullName,
      request: request,
    );
    _refresh();
    return rental;
  }

  /// Solo el Vendedor dueño del artículo responde sus solicitudes (HU-38).
  Future<void> _requireOwner(String rentalId) async {
    final user = _ref.read(authControllerProvider).user;
    final rental = await _repo.findById(rentalId);
    if (user == null || (rental != null && rental.ownerId != user.id)) {
      throw const RentalNotAllowed(
        'Solo el Vendedor del artículo puede responder esta solicitud',
      );
    }
  }

  /// Aprueba una solicitud de renta (HU-38).
  Future<Rental> approve(String rentalId) async {
    await _requireOwner(rentalId);
    final rental = await _repo.approve(rentalId: rentalId);
    _refresh(rentalId);
    return rental;
  }

  /// Rechaza una solicitud de renta con motivo opcional (HU-38).
  Future<Rental> reject(String rentalId, {String? reason}) async {
    await _requireOwner(rentalId);
    final rental = await _repo.reject(rentalId: rentalId, reason: reason);
    _refresh(rentalId);
    return rental;
  }

  /// Paga una renta (HU-14, HU-38). Con [useCredit] aplica saldo a favor
  /// como descuento (HU-40).
  Future<Rental> pay(
    String rentalId, {
    bool forceSuccess = true,
    double useCredit = 0,
  }) async {
    final rental = await _repo.pay(
      rentalId: rentalId,
      forceSuccess: forceSuccess,
      useCredit: useCredit,
    );
    if (rental.creditApplied > 0) {
      await _auditCredit(
        rental,
        'Saldo aplicado al pago',
        -rental.creditApplied,
      );
    }
    _refresh(rentalId);
    return rental;
  }

  Future<Rental> payWithCredit(String rentalId, double useCredit) =>
      pay(rentalId, useCredit: useCredit);

  /// Cancela una renta no pagada (HU-16).
  Future<Rental> cancel(String rentalId) async {
    final rental = await _repo.cancel(rentalId: rentalId);
    _refresh(rentalId);
    return rental;
  }

  /// El Vendedor cancela una renta ya pagada antes de la entrega: acredita
  /// lo pagado como saldo al Rentador e invalida el QR (HU-40).
  Future<Rental> cancelBySeller(
    String rentalId,
    double creditAmount, {
    String? reason,
  }) async {
    await _requireOwner(rentalId);
    final rental = await _repo.cancelBySeller(
      rentalId: rentalId,
      creditAmount: creditAmount,
      reason: reason,
    );
    await _auditCredit(rental, 'Saldo a favor por cancelación', creditAmount);
    _refresh(rentalId);
    return rental;
  }

  Future<Rental> registerReturn(
    String rentalId, {
    String itemCondition = 'Sin daños',
    DateTime? returnedAt,
    double? dailyLateFee,
  }) async {
    final rental = await _repo.registerReturn(
      rentalId: rentalId,
      itemCondition: itemCondition,
      returnedAt: returnedAt,
      dailyLateFee: dailyLateFee,
    );
    if (rental.creditApplied > 0 && rental.hasLateFee) {
      await _auditCredit(
        rental,
        'Saldo aplicado a cargo por retraso',
        -rental.creditApplied,
      );
    }
    _refresh(rentalId);
    return rental;
  }

  Future<CreditBalance> balanceFor(String userId) =>
      _repo.getCreditBalance(userId);

  /// Cada movimiento de saldo queda en la bitácora (HU-40).
  Future<void> _auditCredit(Rental rental, String reason, double delta) async {
    final audit = _ref.read(auditRepositoryProvider);
    final actor = _ref.read(authControllerProvider).user?.fullName ?? 'Sistema';
    final sign = delta >= 0 ? '+' : '-';
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: actor,
        action: AuditAction.creditMovement,
        target: 'Saldo de ${rental.renterName} · "${rental.listingTitle}"',
        timestamp: DateTime.now(),
        newState: '$sign\$${delta.abs().toStringAsFixed(2)}',
        reason: reason,
        subjectId: rental.renterId,
      ),
    );
    _ref.invalidate(auditEntriesProvider);
  }
}
