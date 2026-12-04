import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/chat/data/mock_chat_repository.dart';
import 'package:sruu/features/chat/domain/chat_conversation.dart';
import 'package:sruu/features/chat/domain/chat_repository.dart';
import 'package:sruu/features/chat/presentation/conversation_page.dart';
import 'package:sruu/features/chat/presentation/providers/chat_providers.dart';
import 'package:sruu/features/reports/domain/report.dart';
import 'package:sruu/features/reports/presentation/providers/report_providers.dart';
import 'package:sruu/features/rentals/data/mock_rental_repository.dart';
import 'package:sruu/features/rentals/domain/rental_status.dart';
import 'package:sruu/features/rentals/presentation/providers/rental_actions.dart';
import 'package:sruu/features/rentals/presentation/providers/rentals_providers.dart';

import '../_support/sruu_test_harness.dart';

/// HU-42 · Chat entre Vendedor y Rentador.
void main() {
  group('HU-42 Chat entre Vendedor y Rentador', () {
    group('Unitarias', () {
      test('el chat existe solo con solicitud o renta activa', () {
        expect(chatAllowedFor(RentalStatus.pendingApproval), isTrue);
        expect(chatAllowedFor(RentalStatus.onRent), isTrue);
        expect(chatAllowedFor(RentalStatus.finished), isFalse);
        expect(chatAllowedFor(RentalStatus.cancelled), isFalse);
        expect(chatAllowedFor(RentalStatus.rejected), isFalse);
      });

      test(
        'solo las partes abren y escriben; el mensaje llega en vivo',
        () async {
          final rentals = MockRentalRepository();
          final chat = MockChatRepository();
          final rental = (await rentals.findById('r-2'))!;

          await expectLater(
            chat.openForRental(userId: 'u-intruso', rental: rental),
            throwsA(isA<ChatUnavailable>()),
          );
          final conversation = await chat.openForRental(
            userId: rental.renterId,
            rental: rental,
          );
          final incoming = chat.watchMessages(conversation.id).first;
          await chat.send(
            conversationId: conversation.id,
            senderId: rental.ownerId,
            senderName: rental.ownerName,
            body: 'Paso a Recepción a las 10',
          );
          expect((await incoming).body, 'Paso a Recepción a las 10');
          await expectLater(
            chat.send(
              conversationId: conversation.id,
              senderId: 'u-intruso',
              senderName: 'X',
              body: 'hola',
            ),
            throwsA(isA<ChatUnavailable>()),
          );
        },
      );

      test('una renta finalizada no abre chat', () async {
        final rentals = MockRentalRepository();
        final finished = (await rentals.findById('r-3'))!;
        await expectLater(
          MockChatRepository().openForRental(
            userId: finished.renterId,
            rental: finished,
          ),
          throwsA(isA<ChatUnavailable>()),
        );
      });
    });

    group('Integración', () {
      test('conversación entre ambas partes sin compartir datos', () async {
        final container = appContainer();
        await signIn(container);
        final rental = await container.read(rentalDetailProvider('r-2').future);
        final conversation = await container
            .read(chatActionsProvider)
            .open(rental!);
        await container
            .read(chatActionsProvider)
            .send(conversation.id, '¿Puedo recogerlo mañana?');

        await switchTo(container, Cuentas.laura);
        final list = await container.read(chatConversationsProvider.future);
        expect(list.single.otherUserName('u-laura'), 'Usuario Demo');
        final history = await container.read(
          chatHistoryProvider(conversation.id).future,
        );
        expect(history.single.body, '¿Puedo recogerlo mañana?');
      });

      test('reportar un mensaje lo manda a la cola de moderación', () async {
        final container = appContainer();
        await signIn(container);
        final rental = await container.read(rentalDetailProvider('r-2').future);
        final actions = container.read(chatActionsProvider);
        final conversation = await actions.open(rental!);
        await actions.send(conversation.id, 'Pásame tu CLABE');
        final message = (await container.read(
          chatHistoryProvider(conversation.id).future,
        )).single;

        await actions.report(
          conversationId: conversation.id,
          messageId: message.id,
          reason: 'Pide datos bancarios',
        );

        final reports = await container.read(reportsProvider.future);
        final report = reports.firstWhere((r) => r.targetId == message.id);
        expect(report.type, ReportType.message);
        expect(report.isPending, isTrue);
      });

      test('al terminar la renta el chat se cierra', () async {
        final container = appContainer();
        await signIn(container);
        final rental = await container.read(rentalDetailProvider('r-2').future);
        final conversation = await container
            .read(chatActionsProvider)
            .open(rental!);

        await container.read(rentalActionsProvider).cancel('r-2');
        final list = await container.read(chatConversationsProvider.future);

        expect(list.single.status, ChatStatus.closed);
        await expectLater(
          container.read(chatActionsProvider).send(conversation.id, 'hola'),
          throwsA(isA<ChatClosed>()),
        );
      });

      testWidgets('la pantalla envía mensajes y permite reportarlos', (
        tester,
      ) async {
        final container = appContainer();
        late ChatConversation conversation;
        await tester.runAsync(() async {
          await signIn(container);
          final rental = await container.read(
            rentalDetailProvider('r-2').future,
          );
          conversation = await container
              .read(chatActionsProvider)
              .open(rental!);
        });
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: ChatConversationPage(conversation: conversation),
            ),
          ),
        );
        await settle(tester);
        expect(find.text('Aún no hay mensajes'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Hola Laura');
        await tester.tap(find.byTooltip('Enviar'));
        await settle(tester);

        expect(find.text('Hola Laura'), findsOneWidget);
        // Los mensajes propios no se reportan; los de la otra parte sí.
        expect(find.byTooltip('Reportar mensaje'), findsNothing);

        await tester.runAsync(
          () => container
              .read(chatRepositoryProvider)
              .send(
                conversationId: conversation.id,
                senderId: 'u-laura',
                senderName: 'Laura M.',
                body: 'Te veo en Recepción',
              ),
        );
        await settle(tester);
        expect(find.text('Te veo en Recepción'), findsOneWidget);
        expect(find.byTooltip('Reportar mensaje'), findsOneWidget);
      });
    });
  });
}
