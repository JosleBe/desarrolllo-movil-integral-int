import 'package:flutter/material.dart';

import '../../domain/catalog_enums.dart';

/// Icono y paleta propios de cada categoría. Dan identidad visual a las
/// tarjetas cuando el artículo aún no tiene fotos (estilo Rappi/Airbnb).
class CategoryVisual {
  const CategoryVisual({
    required this.icon,
    required this.start,
    required this.end,
  });

  final IconData icon;
  final Color start;
  final Color end;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [start, end],
  );

  static CategoryVisual of(Category category) => switch (category) {
    Category.calculator => const CategoryVisual(
      icon: Icons.calculate_rounded,
      start: Color(0xFF00A07A),
      end: Color(0xFF006B55),
    ),
    Category.drawingKit => const CategoryVisual(
      icon: Icons.architecture_rounded,
      start: Color(0xFFFF7A59),
      end: Color(0xFFD9381E),
    ),
    Category.laptop => const CategoryVisual(
      icon: Icons.laptop_mac_rounded,
      start: Color(0xFF3D5AFE),
      end: Color(0xFF1A237E),
    ),
    Category.multimeter => const CategoryVisual(
      icon: Icons.electrical_services_rounded,
      start: Color(0xFFFFB400),
      end: Color(0xFFE67E00),
    ),
    Category.book => const CategoryVisual(
      icon: Icons.menu_book_rounded,
      start: Color(0xFF8E44AD),
      end: Color(0xFF512E78),
    ),
    Category.other => const CategoryVisual(
      icon: Icons.category_rounded,
      start: Color(0xFF546E7A),
      end: Color(0xFF263238),
    ),
  };
}
