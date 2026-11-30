import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/auth/presentation/providers/auth_state.dart';
import 'package:sruu/features/reports/data/mock_report_repository.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reports/domain/report_repository.dart';
import 'package:sruu/features/reports/presentation/report_page.dart';

class _FakeAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
    user: User(
      id: 'u-demo',
      email: 'demo@utez.edu.mx',
      fullName: 'Usuario Demo',
    ),
  );
}

void main() {
  Widget buildHost(MockReportRepository repository) {
    return ProviderScope(
      overrides: [
        reportRepositoryProvider.overrideWithValue(repository),
        authControllerProvider.overrideWith(_FakeAuth.new),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push<Report>(
              MaterialPageRoute<Report>(
                builder: (_) => const ReportPage(
                  type: ReportTargetType.publication,
                  targetId: 'l-nuevo',
                ),
              ),
            ),
            child: const Text('Abrir reporte'),
          ),
        ),
      ),
    );
  }

  testWidgets('envía un reporte y vuelve a la pantalla anterior', (
    tester,
  ) async {
    final repository = MockReportRepository();
    final before = await repository.listAll();

    await tester.pumpWidget(buildHost(repository));
    await tester.tap(find.text('Abrir reporte'));
    await tester.pumpAndSettle();

    expect(find.text('Reportar publicación'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Fraude o estafa'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();

    expect(find.text('Abrir reporte'), findsOneWidget);
    final after = await repository.listAll();
    expect(after.length, before.length + 1);
    final created = after.firstWhere((item) => item.targetId == 'l-nuevo');
    expect(created.type, ReportTargetType.publication);
    expect(created.reason, 'Fraude o estafa');
    expect(created.reporterId, 'u-demo');
  });

  testWidgets('no envía un reporte sin motivo', (tester) async {
    final repository = MockReportRepository();
    final before = await repository.listAll();

    await tester.pumpWidget(buildHost(repository));
    await tester.tap(find.text('Abrir reporte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();

    expect(
      find.text('Escribe el motivo del reporte antes de enviarlo'),
      findsOneWidget,
    );
    expect((await repository.listAll()).length, before.length);
  });
}
