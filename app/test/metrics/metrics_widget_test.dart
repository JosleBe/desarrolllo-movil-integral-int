import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/metrics/presentation/metrics_page.dart';

void main() {
  testWidgets('muestra métricas y cambia el periodo', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: MetricsPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Métricas'), findsOneWidget);
    expect(find.text('512'), findsOneWidget);
    expect(find.text('184'), findsOneWidget);
    expect(find.text(r'$19480'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Año'));
    await tester.pumpAndSettle();

    expect(find.text('5380'), findsOneWidget);
    expect(find.text(r'$226400'), findsOneWidget);
  });
}
