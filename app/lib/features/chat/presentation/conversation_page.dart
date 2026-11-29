import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/chat_conversation.dart';
import '../domain/chat_message.dart';
import 'providers/chat_providers.dart';

/// Conversación con envío en tiempo real y reporte de mensajes (HU-42).
class ChatConversationPage extends ConsumerStatefulWidget {
  const ChatConversationPage({super.key, required this.conversation});

  final ChatConversation conversation;

  @override
  ConsumerState<ChatConversationPage> createState() =>
      _ChatConversationPageState();
}

class _ChatConversationPageState
    extends ConsumerState<ChatConversationPage> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).user?.id ?? '';
    final history = ref.watch(chatHistoryProvider(widget.conversation.id));
    final live = ref.watch(chatMessagesProvider(widget.conversation.id));
    final closed = widget.conversation.status == ChatStatus.closed;

    final messages = <ChatMessage>[
      ...(history.value ?? const <ChatMessage>[]),
      ...(live.value ?? const <ChatMessage>[]),
    ];
    final seen = <String>{};
    messages.removeWhere((message) => !seen.add(message.id));
    messages.sort((a, b) => a.sentAt.compareTo(b.sentAt));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.conversation.otherUserName(me)),
            Text(
              widget.conversation.listingTitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: history.isLoading && messages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : messages.isEmpty
                    ? const Center(child: Text('Aún no hay mensajes'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];
                          return _MessageTile(
                            message: message,
                            mine: message.isMine(me),
                            onReport: message.isMine(me)
                                ? null
                                : () => _report(message),
                          );
                        },
                      ),
          ),
          if (closed)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Esta conversación fue cerrada'),
            )
          else
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _send,
                      icon: const Icon(Icons.send),
                      tooltip: 'Enviar',
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    try {
      await ref.read(chatActionsProvider).send(widget.conversation.id, text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo enviar: $e')),
        );
      }
    }
  }

  Future<void> _report(ChatMessage message) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reportar mensaje'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(labelText: 'Motivo'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar a moderación'),
          ),
        ],
      ),
    );
    if (confirmed != true || reasonController.text.trim().isEmpty) return;
    try {
      await ref.read(chatActionsProvider).report(
            conversationId: widget.conversation.id,
            messageId: message.id,
            reason: reasonController.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reporte enviado a moderación')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo reportar: $e')),
        );
      }
    }
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({
    required this.message,
    required this.mine,
    required this.onReport,
  });

  final ChatMessage message;
  final bool mine;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
        color: mine ? theme.colorScheme.primaryContainer : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.7,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.body,
                      style: mine
                          ? TextStyle(color: theme.colorScheme.onPrimaryContainer)
                          : null,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${message.senderName} · ${_hour(message.sentAt)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onReport != null)
                IconButton(
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  tooltip: 'Reportar',
                  onPressed: onReport,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _hour(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
