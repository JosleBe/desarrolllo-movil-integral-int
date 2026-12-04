import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/domain/user.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../rentals/presentation/providers/rentals_providers.dart';
import '../../domain/catalog_enums.dart';
import '../../domain/listing.dart';
import '../../domain/listing_repository.dart';
import 'catalog_providers.dart';

/// Orquesta las acciones del Vendedor sobre sus publicaciones (HU-06/07).
///
/// Exige el permiso de Vendedor activo (HU-05/06), impide borrar con rentas
/// activas o pendientes (HU-07, RN-04) y, al pausar, rechaza las
/// solicitudes sin pagar avisando a cada Rentador (HU-13). Tras cada acción
/// invalida los listados para que el catálogo y "Mis publicaciones" se
/// refresquen.
final listingActionsProvider = Provider<ListingActions>((ref) {
  return ListingActions(ref);
});

class ListingActions {
  ListingActions(this._ref);

  final Ref _ref;

  ListingRepository get _repo => _ref.read(listingRepositoryProvider);

  void _refresh() {
    _ref.invalidate(catalogResultsProvider);
    _ref.invalidate(myListingsProvider);
    _ref.invalidate(featuredListingsProvider);
    _ref.invalidate(categoriesProvider);
  }

  User _seller() {
    final user = _ref.read(authControllerProvider).user;
    if (user == null || !user.permissions.seller) {
      throw const SellerPermissionRequired();
    }
    return user;
  }

  /// Crea una publicación para el usuario autenticado (HU-06).
  Future<Listing> create(ListingDraft draft) async {
    final user = _seller();
    final listing = await _repo.create(
      ownerId: user.id,
      ownerName: user.fullName,
      draft: draft,
    );
    _refresh();
    return listing;
  }

  /// Edita una publicación propia (HU-07).
  Future<Listing> update(String listingId, ListingDraft draft) async {
    final user = _seller();
    final listing = await _repo.update(
      listingId: listingId,
      ownerId: user.id,
      draft: draft,
    );
    _refresh();
    _ref.invalidate(listingDetailProvider(listingId));
    return listing;
  }

  /// Pausa o reactiva una publicación (HU-07). Al pausar, las solicitudes
  /// sin pagar pasan a RECHAZADA (HU-13).
  Future<Listing> setStatus(String listingId, ListingStatus status) async {
    final user = _seller();
    final listing = await _repo.setStatus(
      listingId: listingId,
      ownerId: user.id,
      status: status,
    );
    if (status == ListingStatus.paused) {
      await _ref
          .read(rentalRepositoryProvider)
          .rejectPendingForListing(
            listingId: listingId,
            reason: 'El artículo ya no está disponible',
          );
      _ref.invalidate(sellerRentalsProvider);
      _ref.invalidate(myRentalsProvider);
    }
    _refresh();
    _ref.invalidate(listingDetailProvider(listingId));
    return listing;
  }

  /// Elimina una publicación propia (HU-07). Lanza [ListingHasActiveRentals]
  /// si tiene rentas activas o pendientes.
  Future<void> delete(String listingId) async {
    final user = _seller();
    final blocked = await _ref
        .read(rentalRepositoryProvider)
        .hasBlockingRentals(listingId);
    if (blocked) throw const ListingHasActiveRentals();
    await _repo.delete(listingId: listingId, ownerId: user.id);
    _refresh();
  }
}
