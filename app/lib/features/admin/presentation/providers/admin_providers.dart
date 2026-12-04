import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/env.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../../auth/domain/user.dart';
import '../../../auth/presentation/providers/account_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../catalog/domain/category.dart';
import '../../../catalog/domain/listing.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../data/api_audit_repository.dart';
import '../../data/api_incidence_repository.dart';
import '../../data/mock_audit_repository.dart';
import '../../data/mock_incidence_repository.dart';
import '../../domain/admin_repositories.dart';
import '../../domain/audit_entry.dart';
import '../../domain/incidence.dart';

// ---------------------------------------------------------------------------
// Repositorios (singletons en memoria)
// ---------------------------------------------------------------------------

/// Bitácora: la del servidor con `USE_API`, si no la de memoria (HU-26).
final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  if (Env.useApi) return ApiAuditRepository(ref.watch(dioProvider));
  return MockAuditRepository();
});

final incidenceRepositoryProvider = Provider<IncidenceRepository>((ref) {
  if (Env.useApi) return ApiIncidenceRepository(ref.watch(dioProvider));
  return MockIncidenceRepository(
    ref.watch(rentalRepositoryProvider),
    ref.watch(auditRepositoryProvider),
  );
});

// ---------------------------------------------------------------------------
// Incidencias (HU-22/23)
// ---------------------------------------------------------------------------

final incidencesProvider = FutureProvider<List<Incidence>>((ref) {
  return ref.watch(incidenceRepositoryProvider).listAll();
});

// ---------------------------------------------------------------------------
// Usuarios (HU-24/25)
// ---------------------------------------------------------------------------

final adminUsersProvider = FutureProvider<List<User>>((ref) {
  return ref.watch(authRepositoryProvider).listUsers();
});

// ---------------------------------------------------------------------------
// Bitácora de auditoría (HU-26)
// ---------------------------------------------------------------------------

final auditFiltersProvider =
    NotifierProvider<AuditFiltersController, AuditFilters>(
      AuditFiltersController.new,
    );

class AuditFiltersController extends Notifier<AuditFilters> {
  @override
  AuditFilters build() => const AuditFilters();

  void setActor(String? actor) => state = AuditFilters(
    actor: (actor == null || actor.isEmpty) ? null : actor,
    action: state.action,
    from: state.from,
    to: state.to,
  );

  void setRange(DateTime? from, DateTime? to) => state = AuditFilters(
    actor: state.actor,
    action: state.action,
    from: from,
    to: to,
  );

  void setAction(AuditAction? action) => state = AuditFilters(
    actor: state.actor,
    action: action,
    from: state.from,
    to: state.to,
  );

  void clear() => state = const AuditFilters();
}

/// Cambios de permisos de un usuario con su motivo, más reciente primero
/// (HU-24: el usuario ve por qué se suspendió su permiso).
final permissionHistoryProvider =
    FutureProvider.family<List<AuditEntry>, String>((ref, userId) async {
      final all = await ref
          .watch(auditRepositoryProvider)
          .query(const AuditFilters());
      return all
          .where(
            (e) =>
                e.subjectId == userId &&
                (e.action == AuditAction.permissionSuspended ||
                    e.action == AuditAction.permissionReactivated),
          )
          .toList();
    });

final auditEntriesProvider = FutureProvider<List<AuditEntry>>((ref) {
  final filters = ref.watch(auditFiltersProvider);
  return ref.watch(auditRepositoryProvider).query(filters);
});

// ---------------------------------------------------------------------------
// Moderación del catálogo (HU-27)
// ---------------------------------------------------------------------------

final allListingsProvider = FutureProvider<List<Listing>>((ref) {
  return ref.watch(listingRepositoryProvider).listAll();
});

// ---------------------------------------------------------------------------
// Acciones del Administrador
// ---------------------------------------------------------------------------

final adminActionsProvider = Provider<AdminActions>(AdminActions.new);

class AdminActions {
  AdminActions(this._ref);

  final Ref _ref;

  String get _adminName =>
      _ref.read(authControllerProvider).user?.fullName ?? 'Administrador';

  /// Reporta una incidencia (HU-22) y refresca el listado.
  Future<void> reportIncidence(IncidenceDraft draft) async {
    await _ref.read(incidenceRepositoryProvider).report(draft);
    _ref.invalidate(incidencesProvider);
  }

  /// Resuelve una incidencia (HU-23) y refresca listado y bitácora.
  Future<void> resolveIncidence({
    required String incidenceId,
    required String resolution,
  }) async {
    await _ref
        .read(incidenceRepositoryProvider)
        .resolve(
          incidenceId: incidenceId,
          resolution: resolution,
          resolvedBy: _adminName,
        );
    _ref.invalidate(incidencesProvider);
    _ref.invalidate(auditEntriesProvider);
  }

  /// Cambia el estado de una incidencia (p. ej. En revisión) (HU-23).
  Future<void> updateIncidenceStatus({
    required String incidenceId,
    required IncidenceStatus status,
    String? note,
  }) async {
    await _ref
        .read(incidenceRepositoryProvider)
        .updateStatus(
          incidenceId: incidenceId,
          status: status,
          changedBy: _adminName,
          note: note,
        );
    _ref.invalidate(incidencesProvider);
    _ref.invalidate(auditEntriesProvider);
  }

  /// Suspende un permiso con motivo obligatorio (HU-24, RN-03). Registra en
  /// la bitácora y no afecta al otro permiso (RN-02). Lanza [ReasonRequired]
  /// si el motivo está vacío.
  Future<void> suspendPermission({
    required User user,
    required ManagedPermission permission,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) throw const ReasonRequired();
    await _ref
        .read(authRepositoryProvider)
        .setPermission(
          userId: user.id,
          permission: permission,
          active: false,
          reason: reason.trim(),
        );
    await _recordPermissionChange(
      user: user,
      permission: permission,
      action: AuditAction.permissionSuspended,
      from: 'Activo',
      to: 'Suspendido',
      reason: reason.trim(),
    );
    await _notifyPermission(
      user,
      'Permiso de ${permission.label} suspendido',
      'Motivo: ${reason.trim()}',
    );
    _refreshAdmin();
  }

  /// Reactiva un permiso individual (HU-25). Queda registrado en bitácora
  /// con fecha, administrador y motivo (obligatorio).
  Future<void> reactivatePermission({
    required User user,
    required ManagedPermission permission,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) throw const ReasonRequired();
    await _ref
        .read(authRepositoryProvider)
        .setPermission(
          userId: user.id,
          permission: permission,
          active: true,
          reason: reason.trim(),
        );
    await _recordPermissionChange(
      user: user,
      permission: permission,
      action: AuditAction.permissionReactivated,
      from: 'Suspendido',
      to: 'Activo',
      reason: reason.trim(),
    );
    await _notifyPermission(
      user,
      'Permiso de ${permission.label} reactivado',
      'Motivo: ${reason.trim()}',
    );
    _refreshAdmin();
  }

  /// Pausa una publicación como moderación, con motivo (HU-27).
  Future<void> moderatePause({
    required Listing listing,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) throw const ReasonRequired();
    await _ref
        .read(listingRepositoryProvider)
        .moderatePause(listingId: listing.id, reason: reason.trim());
    await _recordModeration(listing, reason.trim(), 'Pausada');
    await _rejectPending(listing);
    await _notifyOwner(listing, 'Tu publicación fue pausada', reason.trim());
    _refreshModeration();
  }

  /// Elimina una publicación como moderación, con motivo (HU-27).
  Future<void> moderateRemove({
    required Listing listing,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) throw const ReasonRequired();
    await _ref
        .read(listingRepositoryProvider)
        .moderateRemove(listingId: listing.id, reason: reason.trim());
    await _recordModeration(listing, reason.trim(), 'Eliminada');
    await _rejectPending(listing);
    await _notifyOwner(listing, 'Tu publicación fue retirada', reason.trim());
    _refreshModeration();
  }

  /// HU-13: si el artículo deja de estar disponible, las solicitudes sin
  /// pagar pasan a RECHAZADA y se avisa al Rentador.
  Future<void> _rejectPending(Listing listing) async {
    await _ref
        .read(rentalRepositoryProvider)
        .rejectPendingForListing(
          listingId: listing.id,
          reason: 'El artículo ya no está disponible',
        );
    _ref.invalidate(myRentalsProvider);
    _ref.invalidate(sellerRentalsProvider);
  }

  /// HU-27: el Vendedor recibe el motivo de la moderación como aviso.
  Future<void> _notifyOwner(
    Listing listing,
    String title,
    String reason,
  ) async {
    // Con la API el servidor ya avisó al Vendedor con el motivo.
    if (Env.useApi) {
      _ref.invalidate(notificationsProvider);
      return;
    }
    try {
      await _ref
          .read(authRepositoryProvider)
          .notifyUser(
            userId: listing.ownerId,
            title: title,
            message: '${listing.title}. Motivo: $reason',
          );
      _ref.invalidate(notificationsProvider);
    } on Exception {
      // La moderación ya se aplicó: un fallo al notificar no la revierte.
    }
  }

  Future<void> _recordModeration(
    Listing listing,
    String reason,
    String action,
  ) async {
    final audit = _ref.read(auditRepositoryProvider);
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: _adminName,
        action: AuditAction.listingModerated,
        target: 'Publicación "${listing.title}" de ${listing.ownerName}',
        timestamp: DateTime.now(),
        previousState: listing.status.label,
        newState: action,
        reason: reason,
      ),
    );
  }

  // --- Categorías (HU-48) ------------------------------------------------

  Future<void> createCategory(CategoryDraft draft) async {
    final category = await _ref.read(categoryRepositoryProvider).create(draft);
    await _recordCategoryChange(
      category: category,
      action: AuditAction.categoryCreated,
      from: null,
      to: 'Activa',
      reason: null,
    );
    _refreshCategories();
  }

  Future<void> renameCategory(
    CategoryInfo category,
    CategoryDraft draft,
  ) async {
    final updated = await _ref
        .read(categoryRepositoryProvider)
        .rename(category.id, draft);
    await _recordCategoryChange(
      category: updated,
      action: AuditAction.categoryUpdated,
      from: category.name,
      to: updated.name,
      reason: null,
    );
    _refreshCategories();
  }

  /// Desactiva sin borrar artículos y deja rastro en bitácora (HU-48).
  Future<void> setCategoryActive({
    required CategoryInfo category,
    required bool active,
    String? reason,
  }) async {
    if (!active && (reason == null || reason.trim().isEmpty)) {
      throw const ReasonRequired();
    }
    final updated = await _ref
        .read(categoryRepositoryProvider)
        .setActive(id: category.id, active: active, reason: reason?.trim());
    await _recordCategoryChange(
      category: updated,
      action: active
          ? AuditAction.categoryReactivated
          : AuditAction.categoryDeactivated,
      from: category.active ? 'Activa' : 'Inactiva',
      to: active ? 'Activa' : 'Inactiva',
      reason: reason?.trim(),
    );
    _refreshCategories();
  }

  Future<void> _recordCategoryChange({
    required CategoryInfo category,
    required AuditAction action,
    required String? from,
    required String? to,
    required String? reason,
  }) async {
    final audit = _ref.read(auditRepositoryProvider);
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: _adminName,
        action: action,
        target: 'Categoría "${category.name}"',
        timestamp: DateTime.now(),
        previousState: from,
        newState: to,
        reason: reason,
      ),
    );
  }

  void _refreshCategories() {
    _ref.invalidate(adminCategoriesProvider);
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(auditEntriesProvider);
    _ref.invalidate(catalogResultsProvider);
  }

  void _refreshModeration() {
    _ref.invalidate(allListingsProvider);
    _ref.invalidate(catalogResultsProvider);
    _ref.invalidate(auditEntriesProvider);
  }

  Future<void> _recordPermissionChange({
    required User user,
    required ManagedPermission permission,
    required AuditAction action,
    required String from,
    required String to,
    String? reason,
  }) async {
    final audit = _ref.read(auditRepositoryProvider);
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: _adminName,
        action: action,
        target: '${user.fullName} · permiso ${permission.label}',
        timestamp: DateTime.now(),
        previousState: from,
        newState: to,
        reason: reason,
        subjectId: user.id,
      ),
    );
  }

  /// El usuario ve el cambio de su permiso y el motivo (HU-24).
  Future<void> _notifyPermission(
    User user,
    String title,
    String message,
  ) async {
    // Con la API el servidor ya avisó al usuario con el motivo.
    if (Env.useApi) {
      _ref.invalidate(notificationsProvider);
      return;
    }
    try {
      await _ref
          .read(authRepositoryProvider)
          .notifyUser(userId: user.id, title: title, message: message);
      _ref.invalidate(notificationsProvider);
    } on Exception {
      // El cambio de permiso ya se aplicó.
    }
  }

  void _refreshAdmin() {
    _ref.invalidate(adminUsersProvider);
    _ref.invalidate(auditEntriesProvider);
    _ref.invalidate(permissionHistoryProvider);
  }
}
