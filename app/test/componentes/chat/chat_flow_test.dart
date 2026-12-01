import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/storage/token_storage.dart';
import 'package:sruu/features/admin/domain/audit_entry.dart';
import 'package:sruu/features/admin/presentation/providers/admin_providers.dart';
import 'package:sruu/features/auth/data/mock_auth_repository.dart';
import 'package:sruu/features/auth/presentation/providers/auth_controller.dart';
import 'package:sruu/features/catalog/domain/catalog_enums.dart';
import 'package:sruu/features/chat/data/mock_chat_repository.dart';
import 'package:sruu/features/chat/domain/chat_conversation.dart';
import 'package:sruu/features/chat/domain/chat_repository.dart';
import 'package:sruu/features/chat/presentation/providers/chat_providers.dart';
import 'package:sruu/features/rentals/domain/rental.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';

void main() {
  test('el chat solo se abre con renta activa y entre participantes (HU-42)',
      () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final auth = MockAuthRepository(
      TokenStorage(const FlutterSecureStorage()),
    );
    final repository = MockChatRepository();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        chatRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final signedIn = await container.read(authControllerProvider.notifier).login(
          email: 'demo@utez.edu.mx',
          password: 'demo1234',
        );
    expect(signedIn, isTrue);
    final user = container.read(authControllerProvider).user!;

    final rental = Rental(
      id: 'r-chat',
      listingId: 'l-chat',
      listingTitle: 'Calculadora científica',
      renterId: user.id,
      renterName: user.fullName,
      ownerId: 'u-owner',
      ownerName: 'Vendedor UTEZ',
      period: RentalPeriod.day,
      startDate: DateTime(2026, 11, 3),
      endDate: DateTime(2026, 11, 4),
      amount: 25,
      status: RentalStatus.requested,
    );

    expect(chatAllowedFor(rental.status), isTrue);
    expect(chatAllowedFor(RentalStatus.finished), isFalse);
    expect(chatAllowedFor(RentalStatus.cancelled), isFalse);

    final actions = container.read(chatActionsProvider);
    await expectLater(
      actions.open(rental.copyWith(status: RentalStatus.cancelled)),
      throwsA(isA<ChatUnavailable>()),
    );

    final conversation = await actions.open(rental);
    expect(conversation.status, ChatStatus.open);
    expect(conversation.participates(user.id), isTrue);

    final incoming = repository.watchMessages(conversation.id).first;
    await actions.send(conversation.id, '¿A qué hora entregas?');
    final messages = await repository.history(conversation.id);
    expect(messages, hasLength(1));
    expect((await incoming).body, messages.single.body);
  });

  test('reportar deja rastro en bitácora y el cierre bloquea nuevos mensajes',
      () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final auth = MockAuthRepository(
      TokenStorage(const FlutterSecureStorage()),
    );
    final repository = MockChatRepository();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        chatRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.notifier).login(
          email: 'demo@utez.edu.mx',
          password: 'demo1234',
        );
    final user = container.read(authControllerProvider).user!;
    final rental = Rental(
      id: 'r-report',
      listingId: 'l-report',
      listingTitle: 'Multímetro digital',
      renterId: user.id,
      renterName: user.fullName,
      ownerId: 'u-owner',
      ownerName: 'Vendedor UTEZ',
      period: RentalPeriod.day,
      startDate: DateTime(2026, 11, 3),
      endDate: DateTime(2026, 11, 4),
      amount: 40,
      status: RentalStatus.onRent,
    );

    final actions = container.read(chatActionsProvider);
    final conversation = await actions.open(rental);
    await actions.send(conversation.id, 'Mensaje a revisar');
    final message = (await repository.history(conversation.id)).single;
    final report = await actions.report(
      conversationId: conversation.id,
      messageId: message.id,
      reason: '  Contenido sospechoso  ',
    );

    expect(report.messageId, message.id);
    expect(report.reason, 'Contenido sospechoso');

    final audit = await container.read(auditEntriesProvider.future);
    expect(audit.first.action, AuditAction.messageReported);
    expect(audit.first.reason, 'Contenido sospechoso');

    await actions.close(conversation.id);
    await expectLater(
      actions.send(conversation.id, 'Hola de nuevo'),
      throwsA(isA<ChatClosed>()),
    );
  });
}
