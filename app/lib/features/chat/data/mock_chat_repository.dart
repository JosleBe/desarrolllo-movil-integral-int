import 'dart:async';

import '../../rentals/domain/rental.dart';
import '../domain/chat_conversation.dart';
import '../domain/chat_message.dart';
import '../domain/chat_report.dart';
import '../domain/chat_repository.dart';

/// Chat en memoria con streams para pruebas y desarrollo sin backend.
class MockChatRepository implements ChatRepository {
  final Map<String, ChatConversation> _conversations = {};
  final Map<String, List<ChatMessage>> _messages = {};
  final Map<String, StreamController<ChatMessage>> _streams = {};
  int _counter = 0;

  String _nextId(String prefix) => '$prefix-${_counter++}';

  @override
  Future<List<ChatConversation>> listConversations(String userId) async {
    return _conversations.values
        .where((conversation) => conversation.participates(userId))
        .toList();
  }

  @override
  Future<ChatConversation> openForRental({
    required String userId,
    required Rental rental,
  }) async {
    if (!chatAllowedFor(rental.status) ||
        !rental.participantIds.contains(userId)) {
      throw const ChatUnavailable();
    }
    final id = 'chat-${rental.id}';
    final existing = _conversations[id];
    if (existing != null) {
      if (existing.status == ChatStatus.closed) throw const ChatClosed();
      return existing;
    }
    final conversation = ChatConversation(
      id: id,
      rentalId: rental.id,
      listingId: rental.listingId,
      listingTitle: rental.listingTitle,
      renterId: rental.renterId,
      renterName: rental.renterName,
      ownerId: rental.ownerId,
      ownerName: rental.ownerName,
    );
    _conversations[id] = conversation;
    _messages[id] = [];
    return conversation;
  }

  @override
  Future<List<ChatMessage>> history(String conversationId) async {
    return List.unmodifiable(_messages[conversationId] ?? const []);
  }

  @override
  Stream<ChatMessage> watchMessages(String conversationId) {
    final controller = _streams.putIfAbsent(
      conversationId,
      StreamController<ChatMessage>.broadcast,
    );
    return controller.stream;
  }

  @override
  Future<ChatMessage> send({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String body,
  }) async {
    final conversation = _conversation(conversationId);
    if (conversation.status == ChatStatus.closed) throw const ChatClosed();
    // Solo las dos partes de la renta escriben en su chat (HU-42).
    if (!conversation.participates(senderId)) throw const ChatUnavailable();
    final text = body.trim();
    if (text.isEmpty) throw const ChatException('Escribe un mensaje');
    final message = ChatMessage(
      id: _nextId('msg'),
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      body: text,
      sentAt: DateTime.now(),
    );
    _messages.putIfAbsent(conversationId, () => []).add(message);
    _streams[conversationId]?.add(message);
    return message;
  }

  @override
  Future<ChatReport> report({
    required String conversationId,
    required String messageId,
    required String reporterId,
    required String reason,
  }) async {
    _conversation(conversationId);
    final message = (_messages[conversationId] ?? const [])
        .cast<ChatMessage?>()
        .firstWhere((m) => m?.id == messageId, orElse: () => null);
    if (message == null) throw const ChatException('No existe ese mensaje');
    if (reason.trim().isEmpty) {
      throw const ChatException('Indica el motivo del reporte');
    }
    return ChatReport(
      id: _nextId('report'),
      messageId: messageId,
      reason: reason.trim(),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<void> close(String conversationId) async {
    final conversation = _conversation(conversationId);
    _conversations[conversationId] = conversation.copyWith(
      status: ChatStatus.closed,
    );
  }

  ChatConversation _conversation(String id) {
    final conversation = _conversations[id];
    if (conversation == null) {
      throw const ChatException('No existe esa conversación');
    }
    return conversation;
  }
}
