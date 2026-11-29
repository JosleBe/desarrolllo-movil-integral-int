import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config/env.dart';
import '../../../core/storage/token_storage.dart';
import '../../rentals/domain/rental.dart';
import '../domain/chat_conversation.dart';
import '../domain/chat_message.dart';
import '../domain/chat_report.dart';
import '../domain/chat_repository.dart';

/// Implementación HTTP + STOMP del chat (HU-42).
class ApiChatRepository implements ChatRepository {
  ApiChatRepository(this._dio, this._tokenStorage);

  final Dio _dio;
  final TokenStorage _tokenStorage;
  final Map<String, String> _rentalIds = {};

  @override
  Future<List<ChatConversation>> listConversations(String userId) async {
    final response = await _dio.get<List<dynamic>>('/chat/conversations');
    return (response.data ?? const [])
        .map((json) => _conversation(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ChatConversation> openForRental({
    required String userId,
    required Rental rental,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/chat/listings/${rental.listingId}/open',
    );
    final conversation = _conversation(response.data!);
    _rentalIds[conversation.id] = rental.id;
    return conversation;
  }

  @override
  Future<List<ChatMessage>> history(String conversationId) async {
    final response = await _dio.get<List<dynamic>>(
      '/chat/conversations/$conversationId/messages',
    );
    return (response.data ?? const [])
        .map((json) => _message(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Stream<ChatMessage> watchMessages(String conversationId) async* {
    final token = await _tokenStorage.readAccessToken();
    if (token == null) throw const ChatException('Inicia sesión para chatear');
    final base = Uri.parse(Env.apiBaseUrl);
    final uri = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '/api/ws-chat',
      query: 'token=${Uri.encodeQueryComponent(token)}',
    );
    final channel = WebSocketChannel.connect(uri);
    final subscriptionId = 'sub-${DateTime.now().microsecondsSinceEpoch}';
    channel.sink.add('CONNECT\naccept-version:1.2\n\n\x00');
    channel.sink.add(
      'SUBSCRIBE\nid:$subscriptionId\n'
      'destination:/topic/chat/$conversationId\n\n\x00',
    );
    var buffer = '';
    try {
      await for (final raw in channel.stream) {
        if (raw is! String) continue;
        buffer += raw;
        while (buffer.contains('\x00')) {
          final end = buffer.indexOf('\x00');
          final frame = buffer.substring(0, end);
          buffer = buffer.substring(end + 1);
          final message = _frameMessage(frame);
          if (message != null) yield message;
        }
      }
    } finally {
      await channel.sink.close();
    }
  }

  @override
  Future<ChatMessage> send({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String body,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/chat/conversations/$conversationId/messages',
      data: {'body': body},
    );
    return _message(response.data!);
  }

  @override
  Future<ChatReport> report({
    required String conversationId,
    required String messageId,
    required String reporterId,
    required String reason,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/chat/conversations/$conversationId/reports',
      data: {'messageId': messageId, 'reason': reason},
    );
    return ChatReport(
      id: response.data!['id'] as String,
      messageId: response.data!['messageId'] as String,
      reason: response.data!['reason'] as String,
      createdAt: DateTime.parse(response.data!['createdAt'] as String),
    );
  }

  @override
  Future<void> close(String conversationId) async {
    await _dio.patch('/admin/chat/$conversationId/close');
  }

  ChatConversation _conversation(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id'] as String,
      rentalId: _rentalIds[json['id']] ?? '',
      listingId: json['listingId'] as String,
      listingTitle: json['listingTitle'] as String,
      renterId: json['renterId'] as String,
      renterName: json['renterName'] as String,
      ownerId: json['sellerId'] as String,
      ownerName: json['sellerName'] as String,
      status: json['status'] == 'OPEN' ? ChatStatus.open : ChatStatus.closed,
    );
  }

  ChatMessage _message(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      senderId: json['senderId'] as String,
      senderName: json['senderName'] as String,
      body: json['body'] as String,
      sentAt: DateTime.parse(json['sentAt'] as String),
    );
  }

  ChatMessage? _frameMessage(String frame) {
    final split = frame.indexOf('\n\n');
    if (split < 0) return null;
    final headers = <String, String>{};
    for (final line in frame.substring(0, split).split('\n')) {
      final colon = line.indexOf(':');
      if (colon > 0) {
        headers[line.substring(0, colon)] = line.substring(colon + 1);
      }
    }
    if (headers['destination'] != null &&
        !headers['destination']!.startsWith('/topic/chat/')) {
      return null;
    }
    final body = frame.substring(split + 2);
    if (body.isEmpty || !body.trimLeft().startsWith('{')) return null;
    try {
      return _message(jsonDecode(body) as Map<String, dynamic>);
    } on FormatException {
      return null;
    }
  }
}
