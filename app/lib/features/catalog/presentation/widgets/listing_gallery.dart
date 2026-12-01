import 'package:flutter/material.dart';

import '../../domain/catalog_enums.dart';
import 'listing_image.dart';

/// Galería de imágenes de una publicación (HU-09).
///
/// Carrusel a todo el ancho con indicador de página y contador. Sin fotos
/// muestra la portada de la categoría.
class ListingGallery extends StatefulWidget {
  const ListingGallery({
    required this.imageUrls,
    this.category = Category.other,
    this.height = 260,
    super.key,
  });

  final List<String> imageUrls;
  final Category category;
  final double height;

  @override
  State<ListingGallery> createState() => _ListingGalleryState();
}

class _ListingGalleryState extends State<ListingGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    final radius = BorderRadius.circular(24);

    if (urls.isEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: Semantics(
            label: 'Sin imágenes del artículo',
            child: CategoryCover(category: widget.category, iconSize: 72),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, index) => ListingImage(
                source: urls[index],
                category: widget.category,
                semanticLabel: 'Imagen ${index + 1} del artículo',
              ),
            ),
            if (urls.length > 1)
              Positioned(
                right: 12,
                bottom: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      '${_page + 1} / ${urls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
