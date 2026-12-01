import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/diagnostico/presentation/panel_modos_page.dart';

void main() {
  testWidgets('muestra banderas y ejecuta los experimentos', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PanelModosPage()));

    expect(find.text('Ambiente DEV'), findsOneWidget);
    expect(find.text('kDebugMode'), findsOneWidget);
    expect(find.text('kProfileMode'), findsOneWidget);
    expect(find.text('kReleaseMode'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Simular logs seguros'));
    await tester.pump();
    expect(find.textContaining('[EMAIL]'), findsWidgets);
    expect(find.textContaining('[REDACTED]'), findsWidgets);

    final botonFallo = find.widgetWithText(
      OutlinedButton,
      'Provocar fallo controlado',
    );
    await tester.ensureVisible(botonFallo);
    await tester.tap(botonFallo);
    await tester.pump();
    expect(
      find.textContaining('IntegerDivisionByZeroException'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
