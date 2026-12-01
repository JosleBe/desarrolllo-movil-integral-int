import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../domain/catalog_enums.dart';
import 'category_visuals.dart';

/// Imagen de una publicación (HU-09).
///
/// Acepta URL remota, ruta de archivo local (fotos recién elegidas) o un
/// marcador `mock://`. Si no hay imagen utilizable muestra la portada de la
/// categoría.
class ListingImage extends StatelessWidget {
  const ListingImage({
    required this.source,
    required this.category,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    super.key,
  });

  final String? source;
  final Category category;
  final BoxFit fit;
  final String? semanticLabel;

  static bool _isRemote(String s) =>
      s.startsWith('http://') ||
      s.startsWith('https://') ||
      s.startsWith('blob:');

  @override
  Widget build(BuildContext context) {
    final src = source;
    final cover = CategoryCover(category: category);
    if (src == null || src.isEmpty || src.startsWith('mock://')) return cover;

    if (_isRemote(src)) {
      return Image.network(
        src,
        fit: fit,
        semanticLabel: semanticLabel,
        errorBuilder: (_, _, _) => cover,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : cover,
      );
    }
    if (kIsWeb) return cover;
    return Image.file(
      File(src),
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => cover,
    );
  }
}

/// Portada con degradado e icono de la categoría.
class CategoryCover extends StatelessWidget {
  const CategoryCover({required this.category, this.iconSize = 56, super.key});

  final Category category;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final visual = CategoryVisual.of(category);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: visual.gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -iconSize * 0.3,
            bottom: -iconSize * 0.3,
            child: Icon(
              visual.icon,
              size: iconSize * 2.6,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Center(
            child: Icon(visual.icon, size: iconSize, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
