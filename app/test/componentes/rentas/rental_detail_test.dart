import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/presentation/rental_detail_page.dart';

void main() {
  testWidgets('HU-52 el aviso abre el detalle de la renta', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: RentalDetailPage(rentalId: 'r-1')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Detalle de renta'), findsOneWidget);
    expect(find.textContaining('Mult'), findsOneWidget);
    expect(find.textContaining('Confirmada'), findsOneWidget);
  });
}
