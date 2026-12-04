import 'package:flutter/material.dart';

import '../../../../core/widgets/pressable_scale.dart';
import '../../domain/listing.dart';
import '../price_format.dart';
import 'listing_image.dart';

/// Tarjeta de una publicación para el catálogo y "Mis publicaciones".
///
/// Imagen protagonista con favorito e indicador de disponibilidad
/// superpuestos (HU-11, HU-32), título, categoría y precio. Opcionalmente,
/// un pie con acciones del dueño (HU-07).
class ListingCard extends StatelessWidget {
  const ListingCard({
    required this.listing,
    this.onTap,
    this.footer,
    this.favoriteToggle,
    super.key,
  });

  final Listing listing;
  final VoidCallback? onTap;
  final Widget? footer;

  /// Acción de favoritos (HU-32), opcional para otras listas.
  final Widget? favoriteToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PressableScale(
      onTap: onTap,
      scale: 0.98,
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListingImage(
                    source: listing.imageUrls.isEmpty
                        ? null
                        : listing.imageUrls.first,
                    category: listing.category,
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: AvailabilityPill(listing: listing),
                  ),
                  if (favoriteToggle != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: _FavoriteBubble(child: favoriteToggle!),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listing.title,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${listing.category.label} · ${listing.condition.label}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _PriceText(listing: listing)),
                      Icon(
                        Icons.person_outline_rounded,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          listing.ownerName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (footer != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: footer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PriceText extends StatelessWidget {
  const _PriceText({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cheapest = listing.prices.reduce(
      (a, b) => a.amount < b.amount ? a : b,
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: PriceFormat.money(cheapest.amount),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(
            text: ' / ${PriceFormat.periodUnit(cheapest.period)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      semanticsLabel: PriceFormat.lowestLabel(listing),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _FavoriteBubble extends StatelessWidget {
  const _FavoriteBubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        shape: BoxShape.circle,
      ),
      child: IconTheme(
        data: const IconThemeData(color: Color(0xFF10151A)),
        child: child,
      ),
    );
  }
}

/// Indicador de disponibilidad sobre la imagen (HU-11).
///
/// Combina color, punto e texto para no depender solo del color.
class AvailabilityPill extends StatelessWidget {
  const AvailabilityPill({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final available = listing.available;
    final dot = available ? const Color(0xFF00A07A) : const Color(0xFFD9381E);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 9, color: dot),
            const SizedBox(width: 6),
            Text(
              available ? 'Disponible' : 'No disponible',
              style: const TextStyle(
                color: Color(0xFF10151A),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
