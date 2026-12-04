import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_state_views.dart';
import '../../../core/widgets/pressable_scale.dart';
import '../../../core/widgets/skeleton.dart';
import '../domain/catalog_enums.dart';
import '../domain/catalog_filters.dart';
import '../domain/listing.dart';
import 'price_format.dart';
import 'providers/catalog_providers.dart';
import 'widgets/category_visuals.dart';
import 'widgets/favorite_button.dart';
import 'widgets/listing_card.dart';
import 'widgets/listing_image.dart';

/// Catálogo con búsqueda avanzada y filtros combinables (HU-10, HU-11).
///
/// Estructura de descubrimiento: buscador, categorías rápidas, destacados
/// (HU-35) y resultados. La disponibilidad se refresca sola (HU-11).
class CatalogPage extends ConsumerWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(catalogResultsProvider);
    final filters = ref.watch(catalogFiltersProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(catalogResultsProvider);
        ref.invalidate(featuredListingsProvider);
        await ref.read(catalogResultsProvider.future);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1000 ? 3 : (width >= 640 ? 2 : 1);
          const gap = 16.0;
          final cardWidth = (width - 32 - (columns - 1) * gap) / columns;
          // Imagen 16:10 + bloque de texto.
          final cardHeight = cardWidth * 10 / 16 + 112;

          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(child: _SearchHeader()),
              if (filters.isEmpty)
                const SliverToBoxAdapter(child: _FeaturedStrip()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          filters.isEmpty ? 'Todos los útiles' : 'Resultados',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (results.value != null)
                        Text(
                          '${results.value!.length} ${results.value!.length == 1 ? 'artículo' : 'artículos'}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                    ],
                  ),
                ),
              ),
              ...results.when(
                loading: () => [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: SizedBox(height: 420, child: SkeletonList()),
                  ),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: AppErrorView(
                      error: e,
                      onRetry: () => ref.invalidate(catalogResultsProvider),
                    ),
                  ),
                ],
                data: (listings) {
                  if (listings.isEmpty) {
                    return [
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(),
                      ),
                    ];
                  }
                  return [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      sliver: SliverGrid.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisExtent: cardHeight,
                          crossAxisSpacing: gap,
                          mainAxisSpacing: gap,
                        ),
                        itemCount: listings.length,
                        itemBuilder: (context, index) {
                          final listing = listings[index];
                          return ListingCard(
                            listing: listing,
                            favoriteToggle: FavoriteButton(
                              listingId: listing.id,
                            ),
                            onTap: () => context.push(
                              AppRoutes.listingDetail(listing.id),
                            ),
                          );
                        },
                      ),
                    ),
                  ];
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Buscador en píldora, botón de filtros y categorías rápidas.
class _SearchHeader extends ConsumerWidget {
  const _SearchHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(catalogFiltersProvider);
    final scheme = Theme.of(context).colorScheme;
    final activeCount = _activeFilterCount(filters);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar útiles...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: filters.query.isNotEmpty
                        ? IconButton(
                            tooltip: 'Borrar búsqueda',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => ref
                                .read(catalogFiltersProvider.notifier)
                                .setQuery(''),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(color: scheme.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(color: scheme.outlineVariant),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(color: scheme.primary, width: 2),
                    ),
                  ),
                  onChanged: (value) =>
                      ref.read(catalogFiltersProvider.notifier).setQuery(value),
                ),
              ),
              const SizedBox(width: 10),
              Badge(
                isLabelVisible: activeCount > 0,
                label: Text('$activeCount'),
                backgroundColor: scheme.tertiary,
                child: IconButton.filled(
                  tooltip: 'Filtros',
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.secondary,
                    foregroundColor: scheme.onSecondary,
                    minimumSize: const Size(52, 52),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () => showFiltersSheet(context),
                ),
              ),
            ],
          ),
        ),
        const _CategoryChips(),
      ],
    );
  }

  static int _activeFilterCount(CatalogFilters f) {
    var n = 0;
    if (f.category != null) n++;
    if (f.period != null) n++;
    if (f.minPrice != null || f.maxPrice != null) n++;
    if (f.onlyAvailable) n++;
    return n;
  }
}

/// Fila de categorías rápidas con icono (HU-34).
class _CategoryChips extends ConsumerWidget {
  const _CategoryChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(catalogFiltersProvider);
    final controller = ref.read(catalogFiltersProvider.notifier);

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: const Icon(Icons.apps_rounded, size: 18),
              label: const Text('Todo'),
              selected: filters.category == null,
              showCheckmark: false,
              onSelected: (_) => controller.setCategory(null),
            ),
          ),
          for (final category in Category.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(CategoryVisual.of(category).icon, size: 18),
                label: Text(category.label),
                selected: filters.category == category,
                showCheckmark: false,
                onSelected: (selected) =>
                    controller.setCategory(selected ? category : null),
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.grid_view_rounded, size: 18),
            label: const Text('Ver categorías'),
            onPressed: () => context.push(AppRoutes.categories),
          ),
        ],
      ),
    );
  }
}

/// Carrusel de artículos destacados en el inicio (HU-35).
class _FeaturedStrip extends ConsumerWidget {
  const _FeaturedStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = ref.watch(featuredListingsProvider);
    final theme = Theme.of(context);

    return featured.when(
      loading: () => const Padding(
        padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: SkeletonBox(height: 150, radius: 22),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Text('Destacados', style: theme.textTheme.titleLarge),
                ],
              ),
            ),
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) =>
                    _FeaturedCard(listing: items[index]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: () => context.push(AppRoutes.listingDetail(listing.id)),
      scale: 0.97,
      child: Semantics(
        button: true,
        label: 'Destacado: ${listing.title}',
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: SizedBox(
            width: 260,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListingImage(
                  source: listing.imageUrls.isEmpty
                      ? null
                      : listing.imageUrls.first,
                  category: listing.category,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xCC000000)],
                      stops: [0.35, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        listing.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PriceFormat.lowestLabel(listing),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoja de filtros combinables (HU-10, HU-33).
Future<void> showFiltersSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const _FiltersSheet(),
  );
}

class _FiltersSheet extends ConsumerStatefulWidget {
  const _FiltersSheet();

  @override
  ConsumerState<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<_FiltersSheet> {
  late final TextEditingController _minPrice;
  late final TextEditingController _maxPrice;

  @override
  void initState() {
    super.initState();
    final filters = ref.read(catalogFiltersProvider);
    _minPrice = TextEditingController(
      text: filters.minPrice?.toStringAsFixed(0) ?? '',
    );
    _maxPrice = TextEditingController(
      text: filters.maxPrice?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _minPrice.dispose();
    _maxPrice.dispose();
    super.dispose();
  }

  void _applyPrice() {
    ref
        .read(catalogFiltersProvider.notifier)
        .setPriceRange(
          min: double.tryParse(_minPrice.text.trim()),
          max: double.tryParse(_maxPrice.text.trim()),
        );
  }

  void _clear() {
    _minPrice.clear();
    _maxPrice.clear();
    ref.read(catalogFiltersProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(catalogFiltersProvider);
    final controller = ref.read(catalogFiltersProvider.notifier);
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Filtros', style: theme.textTheme.titleLarge),
                ),
                if (!filters.isEmpty)
                  TextButton.icon(
                    onPressed: _clear,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Limpiar'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Categoría', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in Category.values)
                  ChoiceChip(
                    label: Text(c.label),
                    selected: filters.category == c,
                    showCheckmark: false,
                    onSelected: (s) => controller.setCategory(s ? c : null),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Periodo de renta', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in RentalPeriod.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: filters.period == p,
                    showCheckmark: false,
                    onSelected: (s) => controller.setPeriod(s ? p : null),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Rango de precio', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minPrice,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Mínimo',
                      prefixText: '\$ ',
                    ),
                    onChanged: (_) => _applyPrice(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _maxPrice,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Máximo',
                      prefixText: '\$ ',
                    ),
                    onChanged: (_) => _applyPrice(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Solo disponibles'),
              subtitle: const Text('Oculta lo que ya está reservado'),
              value: filters.onlyAvailable,
              onChanged: controller.setOnlyAvailable,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Ver resultados'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(catalogFiltersProvider);
    final controller = ref.read(catalogFiltersProvider.notifier);

    // Sugerencias concretas para ampliar la búsqueda (HU-10).
    final suggestions = <Widget>[
      if (filters.onlyAvailable)
        ActionChip(
          avatar: const Icon(Icons.event_available_rounded, size: 18),
          label: const Text('Incluir no disponibles'),
          onPressed: () => controller.setOnlyAvailable(false),
        ),
      if (filters.category != null)
        ActionChip(
          avatar: const Icon(Icons.apps_rounded, size: 18),
          label: const Text('Todas las categorías'),
          onPressed: () => controller.setCategory(null),
        ),
      if (filters.minPrice != null || filters.maxPrice != null)
        ActionChip(
          avatar: const Icon(Icons.payments_outlined, size: 18),
          label: const Text('Cualquier precio'),
          onPressed: () => controller.setPriceRange(),
        ),
      if (filters.period != null)
        ActionChip(
          avatar: const Icon(Icons.schedule_rounded, size: 18),
          label: const Text('Cualquier periodo'),
          onPressed: () => controller.setPeriod(null),
        ),
    ];

    return AppEmptyView(
      icon: Icons.search_off_rounded,
      title: 'Sin coincidencias',
      message:
          'Prueba con otras palabras o quita algunos filtros para ampliar '
          'la búsqueda.',
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (suggestions.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: suggestions,
            ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: controller.clear,
            child: const Text('Limpiar filtros'),
          ),
        ],
      ),
    );
  }
}
