import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../../core/widgets/pressable_scale.dart';
import '../domain/category.dart';
import 'providers/catalog_providers.dart';
import 'widgets/category_visuals.dart';

/// Navegación por categorías con conteo (HU-34).
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      body: AsyncContentView<List<CategoryInfo>>(
        value: categories,
        onRetry: () => ref.invalidate(categoriesProvider),
        isEmpty: (items) => items.isEmpty,
        emptyMessage: 'No hay categorías activas',
        emptyIcon: Icons.category_outlined,
        builder: (items) => LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 720 ? 3 : 2;
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.15,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) => _CategoryTile(
                info: items[index],
                onTap: () => _open(context, ref, items[index]),
              ),
            );
          },
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, CategoryInfo category) {
    final mapped = category.catalogCategory;
    if (mapped == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Esta categoría aún no tiene artículos compatibles'),
        ),
      );
      return;
    }
    ref.read(catalogFiltersProvider.notifier).setCategory(mapped);
    Navigator.of(context).pop();
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.info, required this.onTap});

  final CategoryInfo info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mapped = info.catalogCategory;
    final visual = mapped == null ? null : CategoryVisual.of(mapped);
    final scheme = Theme.of(context).colorScheme;
    final count = '${info.count} ${info.count == 1 ? 'artículo' : 'artículos'}';

    return Semantics(
      button: true,
      label: '${info.name}, $count',
      child: PressableScale(
        onTap: onTap,
        scale: 0.97,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient:
                visual?.gradient ??
                LinearGradient(
                  colors: [scheme.outline, scheme.onSurfaceVariant],
                ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -14,
                bottom: -14,
                child: Icon(
                  visual?.icon ?? Icons.category_rounded,
                  size: 96,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      visual?.icon ?? Icons.category_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          count,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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
