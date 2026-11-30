import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/auth/domain/user.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/auth/presentation/providers/auth_state.dart';
import 'package:sruu/features/reviews/data/mock_review_repository.dart';
import 'package:sruu/features/reviews/domain/review_repository.dart';
import 'package:sruu/features/reviews/presentation/review_form_page.dart';
import 'package:sruu/features/reviews/presentation/reviews_page.dart';

class _FakeAuth extends AuthController {
  _FakeAuth(this.user);

  final User user;

  @override
  AuthState build() => AuthState(user: user);
}

void main() {
  const demoUser = User(
    id: 'u-demo',
    email: 'demo@utez.edu.mx',
    fullName: 'Usuario Demo',
  );

  testWidgets('publica una reseña desde el formulario', (tester) async {
    final repository = MockReviewRepository();
    final before = await repository.listForSeller('u-demo');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith(() => _FakeAuth(demoUser)),
        ],
        child: const MaterialApp(
          home: ReviewFormPage(rentalId: 'r-nuevo', sellerId: 'u-demo'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('rating-5')));
    await tester.enterText(find.byType(TextField).first, 'Muy buena renta');
    await tester.tap(find.text('Enviar reseña'));
    await tester.pumpAndSettle();

    final after = await repository.listForSeller('u-demo');
    expect(after.length, before.length + 1);
    expect(after.first.comment, 'Muy buena renta');
    expect(after.first.rating, 5);
  });

  testWidgets('el vendedor responde una reseña sin respuesta', (tester) async {
    final repository = MockReviewRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reviewRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith(() => _FakeAuth(demoUser)),
        ],
        child: const MaterialApp(home: ReviewsPage(sellerId: 'u-demo')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('2 reseñas · 3 rentas completadas'), findsOneWidget);
    expect(find.text('Responder'), findsOneWidget);

    await tester.tap(find.text('Responder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Gracias por tu opinión',
    );
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(find.text('Respuesta: Gracias por tu opinión'), findsOneWidget);
    expect(find.text('Responder'), findsNothing);
  });
}
