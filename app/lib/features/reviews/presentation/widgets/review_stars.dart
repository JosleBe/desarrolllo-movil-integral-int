import 'package:flutter/material.dart';

class ReviewStars extends StatelessWidget {
  const ReviewStars({
    required this.rating,
    this.size = 18,
    this.color,
    super.key,
  });

  final double rating;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final starColor = color ?? Theme.of(context).colorScheme.tertiary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final remaining = rating - index;
        final icon = remaining >= 1
            ? Icons.star_rounded
            : remaining >= 0.5
            ? Icons.star_half_rounded
            : Icons.star_border_rounded;
        return Icon(icon, size: size, color: starColor);
      }),
    );
  }
}
