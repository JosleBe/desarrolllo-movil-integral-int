import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/catalog_providers.dart';

/// Botón de favorito que se muestra sobre la tarjeta (HU-32).
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({required this.listingId, super.key});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(favoriteIdsProvider).value ?? const <String>[];
    final selected = ids.contains(listingId);

    return IconButton(
      tooltip: selected ? 'Quitar de favoritos' : 'Agregar a favoritos',
      icon: Icon(
        selected ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: selected ? const Color(0xFFFF4D4F) : null,
      ),
      onPressed: () => ref
          .read(favoriteActionsProvider)
          .toggle(listingId, favorite: !selected),
    );
  }
}
