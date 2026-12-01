import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../domain/catalog_enums.dart';
import '../domain/listing.dart';
import 'listing_form_page.dart';
import 'price_format.dart';
import 'providers/catalog_providers.dart';
import 'providers/listing_actions.dart';
import 'widgets/listing_image.dart';

/// Panel "Mis publicaciones" del Vendedor (HU-07).
///
/// Lista las publicaciones propias con acciones de editar, pausar,
/// reactivar y eliminar. La eliminación respeta la regla de no borrar con
/// rentas activas (RN-04).
class MyListingsPage extends ConsumerWidget {
  const MyListingsPage({this.readOnly = false, super.key});

  /// Solo consulta, sin acciones (perfil sin permiso de Vendedor, HU-04/05).
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(myListingsProvider);

    return Scaffold(
      appBar: readOnly ? AppBar(title: const Text('Mis publicaciones')) : null,
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ListingFormPage(),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Publicar'),
            ),
      body: AsyncContentView<List<Listing>>(
        value: listings,
        onRetry: () => ref.invalidate(myListingsProvider),
        isEmpty: (items) => items.isEmpty,
        emptyTitle: 'Aún no publicas nada',
        emptyMessage:
            'Toca "Publicar" para crear tu primera publicación y empezar a '
            'rentar tus útiles.',
        emptyIcon: Icons.inventory_2_outlined,
        builder: (items) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) =>
              _MyListingTile(listing: items[index], readOnly: readOnly),
        ),
      ),
    );
  }
}

class _MyListingTile extends ConsumerWidget {
  const _MyListingTile({required this.listing, required this.readOnly});

  final Listing listing;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paused = listing.status == ListingStatus.paused;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 88,
                    height: 88,
                    child: ListingImage(
                      source: listing.imageUrls.isEmpty
                          ? null
                          : listing.imageUrls.first,
                      category: listing.category,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PriceFormat.lowestLabel(listing),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: paused
                              ? scheme.surfaceContainerHighest
                              : scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          listing.status.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: paused
                                ? scheme.onSurfaceVariant
                                : scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!readOnly) const SizedBox(height: 8),
            if (!readOnly)
              Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ListingFormPage(listing: listing),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                  TextButton.icon(
                    onPressed: () => _toggleStatus(context, ref, paused),
                    icon: Icon(
                      paused ? Icons.play_arrow : Icons.pause,
                      size: 18,
                    ),
                    label: Text(paused ? 'Reactivar' : 'Pausar'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: () => _confirmDelete(context, ref),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Eliminar'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStatus(
    BuildContext context,
    WidgetRef ref,
    bool paused,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref
        .read(listingActionsProvider)
        .setStatus(
          listing.id,
          paused ? ListingStatus.active : ListingStatus.paused,
        );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          paused ? 'Publicación reactivada' : 'Publicación pausada',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar publicación'),
        content: Text('¿Seguro que quieres eliminar "${listing.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(listingActionsProvider).delete(listing.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Publicación eliminada')),
      );
    } on Exception catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('CatalogException: ', '')),
        ),
      );
    }
  }
}
