import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/env.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../admin/domain/audit_entry.dart';
import '../../../admin/presentation/providers/admin_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../rentals/domain/rental.dart';
import '../../data/api_chat_repository.dart';
import '../../data/mock_chat_repository.dart';
import '../../domain/chat_conversation.dart';
import '../../domain/chat_message.dart';
import '../../domain/chat_report.dart';
import '../../domain/chat_repository.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  if (Env.useApi) {
    return ApiChatRepository(
      ref.watch(dioProvider),
      ref.watch(tokenStorageProvider),
    );
  }
  return MockChatRepository();
});

final chatConversationsProvider = FutureProvider<List<ChatConversation>>((
  ref,
) async {
  final user = ref.watch(authControllerProvider).user;
  if (user == null) return const <ChatConversation>[];
  return ref.watch(chatRepositoryProvider).listConversations(user.id);
});

final chatHistoryProvider = FutureProvider.family<List<ChatMessage>, String>((
  ref,
  conversationId,
) {
  return ref.watch(chatRepositoryProvider).history(conversationId);
});

final chatMessagesProvider = StreamProvider.family<List<ChatMessage>, String>((
  ref,
  conversationId,
) {
  return _accumulate(
    ref.watch(chatRepositoryProvider).watchMessages(conversationId),
  );
});

Stream<List<ChatMessage>> _accumulate(Stream<ChatMessage> source) async* {
  final messages = <ChatMessage>[];
  await for (final message in source) {
    messages.add(message);
    yield List.unmodifiable(messages);
  }
}

final chatActionsProvider = Provider<ChatActions>(ChatActions.new);

class ChatActions {
  ChatActions(this._ref);

  final Ref _ref;

  String get _userId => _ref.read(authControllerProvider).user?.id ?? '';

  String get _userName =>
      _ref.read(authControllerProvider).user?.fullName ?? 'Usuario';

  Future<ChatConversation> open(Rental rental) async {
    final conversation = await _ref.read(chatRepositoryProvider).openForRental(
          userId: _userId,
          rental: rental,
        );
    _ref.invalidate(chatConversationsProvider);
    return conversation;
  }

  Future<void> send(String conversationId, String body) async {
    await _ref.read(chatRepositoryProvider).send(
          conversationId: conversationId,
          senderId: _userId,
          senderName: _userName,
          body: body,
        );
  }

  /// Reporta el mensaje y lo asienta en la bitácora (HU-42, HU-46).
  Future<ChatReport> report({
    required String conversationId,
    required String messageId,
    required String reason,
  }  ) async {
    final trimmed = reason.trim();
    final report = await _ref.read(chatRepositoryProvider).report(
          conversationId: conversationId,
          messageId: messageId,
          reporterId: _userId,
          reason: trimmed,
        );
    final audit = _ref.read(auditRepositoryProvider);
    await audit.record(
      AuditEntry(
        id: audit.generateId(),
        actor: _userName,
        action: AuditAction.messageReported,
        target: 'Mensaje $messageId',
        timestamp: DateTime.now(),
        newState: 'Pendiente de moderación',
        reason: trimmed,
      ),
    );
    _ref.invalidate(auditEntriesProvider);
    return report;
  }

  Future<void> close(String conversationId) async {
    await _ref.read(chatRepositoryProvider).close(conversationId);
    _ref.invalidate(chatConversationsProvider);
  }
}
