import '../../rentals/domain/rental.dart';
import 'chat_conversation.dart';
import 'chat_message.dart';
import 'chat_report.dart';

class ChatException implements Exception {
  const ChatException(this.message);
  final String message;
  @override
  String toString() => 'ChatException: $message';
}

class ChatUnavailable extends ChatException {
  const ChatUnavailable()
    : super('El chat solo existe mientras haya una solicitud o renta activa');
}

class ChatClosed extends ChatException {
  const ChatClosed() : super('Esta conversación ya fue cerrada');
}

/// Contrato de mensajería en tiempo real (HU-42).
abstract interface class ChatRepository {
  Future<List<ChatConversation>> listConversations(String userId);

  Future<ChatConversation> openForRental({
    required String userId,
    required Rental rental,
  });

  Future<List<ChatMessage>> history(String conversationId);

  Stream<ChatMessage> watchMessages(String conversationId);

  Future<ChatMessage> send({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String body,
  });

  Future<ChatReport> report({
    required String conversationId,
    required String messageId,
    required String reporterId,
    required String reason,
  });

  Future<void> close(String conversationId);
}
