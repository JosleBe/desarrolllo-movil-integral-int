import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/async_state_views.dart';
import '../domain/chat_conversation.dart';
import 'providers/chat_providers.dart';

/// Lista de conversaciones activas (HU-42).
class ChatListPage extends ConsumerWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(chatConversationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: conversations.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          error: e,
          onRetry: () => ref.invalidate(chatConversationsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aún no tienes chats. Abre uno desde una solicitud o renta activa.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final chat = items[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(chat.listingTitle),
                  subtitle: Text(
                    chat.status == ChatStatus.closed
                        ? 'Cerrado'
                        : 'Toca para continuar la conversación',
                  ),
                  onTap: () =>
                      context.push(AppRoutes.chat(chat.id), extra: chat),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
