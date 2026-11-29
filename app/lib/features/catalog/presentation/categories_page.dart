import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/category.dart';
import 'providers/catalog_providers.dart';

/// Navegación por categorías con conteo (HU-34).
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No hay categorías activas'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final category = items[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: Text(category.name),
                  subtitle: Text('${category.count} ${category.count == 1 ? 'artículo' : 'artículos'}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, ref, category),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, CategoryInfo category) {
    final mapped = category.catalogCategory;
    if (mapped == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esta categoría aún no tiene artículos compatibles')),
      );
      return;
    }
    ref.read(catalogFiltersProvider.notifier).setCategory(mapped);
    Navigator.of(context).pop();
  }
}
