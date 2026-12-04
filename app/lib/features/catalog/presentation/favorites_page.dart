import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_state_views.dart';
import 'providers/catalog_providers.dart';
import 'widgets/favorite_button.dart';
import 'widgets/listing_card.dart';

/// Lista de favoritos sincronizados (HU-32).
class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mis favoritos')),
      body: favorites.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          error: e,
          onRetry: () => ref.invalidate(favoritesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aún no guardas artículos. Toca el corazón en una publicación '
                  'para verla aquí.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final listing = items[index];
              return ListingCard(
                listing: listing,
                favoriteToggle: FavoriteButton(listingId: listing.id),
                onTap: () => context.push(AppRoutes.listingDetail(listing.id)),
              );
            },
          );
        },
      ),
    );
  }
}
