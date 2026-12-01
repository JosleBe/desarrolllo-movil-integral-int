import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_state_views.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../rentals/presentation/providers/rental_actions.dart';
import '../../rentals/presentation/rent_request_page.dart';
import '../../reports/domain/report.dart';
import '../../reports/presentation/report_dialog.dart';
import '../../reviews/presentation/user_profile_page.dart';
import '../../reviews/presentation/widgets/listing_reviews_section.dart';
import '../domain/listing.dart';
import 'price_format.dart';
import 'providers/catalog_providers.dart';
import 'widgets/category_visuals.dart';
import 'widgets/favorite_button.dart';
import 'widgets/listing_card.dart';
import 'widgets/listing_gallery.dart';
import 'widgets/listing_image.dart';

/// Detalle de una publicación (HU-08, HU-09, HU-11).
///
/// Muestra galería, descripción, categoría, estado del artículo y todos
/// los periodos con su precio antes de solicitar la renta.
class ListingDetailPage extends ConsumerWidget {
  const ListingDetailPage({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(listingDetailProvider(listingId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle'),
        actions: [
          FavoriteButton(listingId: listingId),
          const SizedBox(width: 4),
        ],
      ),
      body: AsyncContentView<Listing?>(
        value: detail,
        onRetry: () => ref.invalidate(listingDetailProvider(listingId)),
        isEmpty: (listing) => listing == null,
        emptyTitle: 'Publicación no encontrada',
        emptyMessage: 'La publicación ya no está disponible.',
        emptyIcon: Icons.inventory_2_outlined,
        builder: (listing) => _DetailBody(listing: listing!),
      ),
      bottomNavigationBar: detail.maybeWhen(
        data: (listing) => listing == null ? null : _RentBar(listing: listing),
        orElse: () => null,
      ),
    );
  }
}

/// Barra fija inferior con precio y llamada a la acción (estilo Airbnb).
class _RentBar extends ConsumerWidget {
  const _RentBar({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Permisos y disponibilidad (HU-05, HU-11, HU-13).
    ref.watch(authControllerProvider);
    final deny = ref.read(rentalActionsProvider).denyReason(listing);
    final cheapest = listing.prices.reduce(
      (a, b) => a.amount < b.amount ? a : b,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Desde',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: PriceFormat.money(cheapest.amount),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: ' / ${PriceFormat.periodUnit(cheapest.period)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: deny == null
                          ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    RentRequestPage(listing: listing),
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: Text(
                        listing.isRentable
                            ? 'Solicitar renta'
                            : 'No disponible',
                      ),
                    ),
                    if (deny != null && listing.isRentable) ...[
                      const SizedBox(height: 4),
                      Text(
                        deny,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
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
    final scheme = theme.colorScheme;
    final related = ref.watch(relatedListingsProvider(listing.id));

    final galleryHeight = (MediaQuery.sizeOf(context).height * 0.34).clamp(
      180.0,
      320.0,
    );

    // Detalle corto: se construye completo (también para lectores de pantalla).
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              ListingGallery(
                imageUrls: listing.imageUrls,
                category: listing.category,
                height: galleryHeight,
              ),
              Positioned(
                left: 12,
                top: 12,
                child: AvailabilityPill(listing: listing),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(listing.title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: CategoryVisual.of(listing.category).icon,
                label: listing.category.label,
              ),
              _InfoChip(
                icon: Icons.verified_outlined,
                label: listing.condition.label,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Text(
                  listing.ownerName.isEmpty
                      ? '?'
                      : listing.ownerName[0].toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              title: Text(listing.ownerName, style: theme.textTheme.titleSmall),
              subtitle: const Text('Publicado por · Ver reputación'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => UserProfilePage(
                    userId: listing.ownerId,
                    displayName: listing.ownerName,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Descripción', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(listing.description, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 24),
          Text('Precios y periodos', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final option in listing.prices)
                _PriceTile(
                  label: option.period.label,
                  price: PriceFormat.money(option.amount),
                ),
            ],
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Cargo por devolución tardía: '
                      '${PriceFormat.money(listing.lateFeePerDay)} por día.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ListingReviewsSection(listingId: listing.id),
          const SizedBox(height: 24),
          Text(
            'También te puede interesar',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          related.when(
            loading: () => const SkeletonBox(height: 72, radius: 18),
            error: (_, _) => const Text('No pudimos cargar sugerencias.'),
            data: (items) {
              if (items.isEmpty) {
                return const Text('No hay artículos relacionados.');
              }
              return Column(
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(10),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 56,
                              height: 56,
                              child: ListingImage(
                                source: item.imageUrls.isEmpty
                                    ? null
                                    : item.imageUrls.first,
                                category: item.category,
                              ),
                            ),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.category.label),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () =>
                              context.push(AppRoutes.listingDetail(item.id)),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: () => showReportDialog(
                context: context,
                ref: ref,
                type: ReportType.listing,
                targetId: listing.id,
                targetLabel: listing.title,
              ),
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Reportar publicación'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.price});

  final String label;
  final String price;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 104),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
        color: scheme.surfaceContainerLowest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            price,
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
