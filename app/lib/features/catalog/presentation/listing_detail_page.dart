import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/app_theme_scope.dart';
import '../../../core/widgets/async_state_view.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../reports/domain/report.dart';
import '../../reports/presentation/report_page.dart';
import '../../reviews/presentation/review_form_page.dart';
import '../../reviews/presentation/reviews_page.dart';
import '../../reviews/domain/review.dart';
import '../../reviews/domain/review_repository.dart';
import '../../rentals/presentation/rent_request_page.dart';
import '../domain/listing.dart';
import 'price_format.dart';
import 'providers/catalog_providers.dart';
import 'widgets/favorite_button.dart';
import 'widgets/listing_gallery.dart';

/// Detalle de una publicación (HU-08, HU-09, HU-11).
///
/// Muestra galería, descripción, categoría, estado del artículo y todos
/// los periodos con su precio.
class ListingDetailPage extends ConsumerWidget {
  const ListingDetailPage({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(listingDetailProvider(listingId));

    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detalle'),
          actions: [
            FavoriteButton(listingId: listingId),
            IconButton(
              icon: const Icon(Icons.flag_outlined),
              tooltip: 'Reportar publicación',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReportPage(
                    type: ReportTargetType.publication,
                    targetId: listingId,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: AsyncStateView<Listing?>(
          value: detail,
          onRetry: () => ref.invalidate(listingDetailProvider(listingId)),
          emptyMessage: 'La publicación ya no está disponible.',
          builder: (context, listing) {
            if (listing == null) {
              return const EmptyStateView(
                title: 'Publicación no disponible',
                message: 'Es posible que el vendedor la haya retirado.',
              );
            }
            return _DetailBody(listing: listing);
          },
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final related = ref.watch(relatedListingsProvider(listing.id));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListingGallery(imageUrls: listing.imageUrls),
        const SizedBox(height: 16),
        Row(
          children: [
            Chip(label: Text(listing.category.label)),
            const SizedBox(width: 8),
            Chip(label: Text(listing.condition.label)),
          ],
        ),
        const SizedBox(height: 12),
        Text(listing.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Publicado por ${listing.ownerName}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Text(listing.description, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 24),
        Text('Precios y periodos', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ...listing.prices.map(
          (option) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(option.period.label),
            trailing: Text(
              PriceFormat.money(option.amount),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SellerReputation(
          sellerId: listing.ownerId,
          sellerName: listing.ownerName,
        ),
        _ReviewRentalAction(rentalId: listing.id, sellerId: listing.ownerId),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: listing.isRentable
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RentRequestPage(listing: listing),
                  ),
                )
              : null,
          icon: const Icon(Icons.shopping_cart_outlined),
          label: Text(listing.isRentable ? 'Solicitar renta' : 'No disponible'),
        ),
        const SizedBox(height: 32),
        Text('También te puede interesar', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        related.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Text('No pudimos cargar sugerencias.'),
          data: (items) {
            if (items.isEmpty) {
              return const Text('No hay artículos relacionados.');
            }
            return Column(
              children: [
                for (final item in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(item.title),
                    subtitle: Text(item.category.label),
                    onTap: () => context.push(AppRoutes.listingDetail(item.id)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SellerReputation extends ConsumerWidget {
  const _SellerReputation({required this.sellerId, required this.sellerName});

  final String sellerId;
  final String sellerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reputation = ref.watch(sellerReputationProvider(sellerId));
    return AsyncStateView<Reputation>(
      value: reputation,
      onRetry: () => ref.invalidate(sellerReputationProvider(sellerId)),
      builder: (context, data) => Row(
        children: [
          const Icon(Icons.star, color: Colors.amber, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              data.ratingCount == 0
                  ? 'Reputación de $sellerName: sin reseñas'
                  : 'Reputación de $sellerName: '
                        '${data.average.toStringAsFixed(1)} '
                        '(${data.ratingCount} reseñas, '
                        '${data.completedRentals} rentas completadas)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ReviewsPage(sellerId: sellerId),
              ),
            ),
            child: const Text('Ver reseñas'),
          ),
        ],
      ),
    );
  }
}

class _ReviewRentalAction extends ConsumerWidget {
  const _ReviewRentalAction({required this.rentalId, required this.sellerId});

  final String rentalId;
  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowed = ref.watch(canReviewRentalProvider(rentalId));
    if (allowed.value != true) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ReviewFormPage(rentalId: rentalId, sellerId: sellerId),
          ),
        ),
        icon: const Icon(Icons.rate_review_outlined),
        label: const Text('Calificar esta renta'),
      ),
    );
  }
}
