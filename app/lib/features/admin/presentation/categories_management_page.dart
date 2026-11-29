import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/domain/category.dart';
import '../../catalog/presentation/providers/catalog_providers.dart';
import 'providers/admin_providers.dart';

/// Gestión de categorías: crear, editar y desactivar sin borrar (HU-48).
class CategoriesManagementPage extends ConsumerWidget {
  const CategoriesManagementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(adminCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gestionar categorías')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showForm(context, ref),
        tooltip: 'Nueva categoría',
        child: const Icon(Icons.add),
      ),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('Aún no hay categorías'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final category = items[index];
              return Card(
                child: ListTile(
                  leading: Icon(
                    category.active ? Icons.category : Icons.category_outlined,
                    color: category.active ? null : Colors.grey,
                  ),
                  title: Text(
                    category.name,
                    style: category.active
                        ? null
                        : const TextStyle(
                            decoration: TextDecoration.lineThrough,
                          ),
                  ),
                  subtitle: Text(
                    '${category.slug} · ${category.count} artículos'
                    '${category.active ? '' : ' · inactiva'}',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (option) => _act(context, ref, category, option),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Text(category.active ? 'Desactivar' : 'Reactivar'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    CategoryInfo category,
    String option,
  ) async {
    if (option == 'edit') {
      _showForm(context, ref, existing: category);
      return;
    }
    final reason = category.active
        ? await _askReason(context, category)
        : null;
    if (category.active && (reason == null || reason.isEmpty)) return;
    try {
      await ref.read(adminActionsProvider).setCategoryActive(
            category: category,
            active: !category.active,
            reason: reason,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar: $e')),
        );
      }
    }
  }

  Future<void> _showForm(
    BuildContext context,
    WidgetRef ref, {
    CategoryInfo? existing,
  }) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final slug = TextEditingController(text: existing?.slug ?? '');
    final description = TextEditingController(text: existing?.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Nueva categoría' : 'Editar categoría'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nombre'),
              autofocus: true,
            ),
            TextField(
              controller: slug,
              decoration: const InputDecoration(
                labelText: 'Identificador (opcional)',
              ),
            ),
            TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (saved != true || name.text.trim().isEmpty) return;

    final draft = CategoryDraft(
      name: name.text.trim(),
      slug: slug.text.trim().isEmpty ? null : slug.text.trim(),
      description: description.text.trim().isEmpty
          ? null
          : description.text.trim(),
    );
    try {
      final actions = ref.read(adminActionsProvider);
      if (existing == null) {
        await actions.createCategory(draft);
      } else {
        await actions.renameCategory(existing, draft);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar: $e')),
        );
      }
    }
  }

  Future<String?> _askReason(BuildContext context, CategoryInfo category) async {
    final reason = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Desactivar "${category.name}"'),
        content: TextFormField(
          controller: reason,
          decoration: const InputDecoration(labelText: 'Motivo'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(reason.text.trim()),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
  }
}
