import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../domain/account.dart';
import 'providers/account_providers.dart';

typedef NotificationTapHandler = void Function(
  BuildContext context,
  AppNotification notification,
);

final notificationTapHandlerProvider = Provider<NotificationTapHandler?>((
  ref,
) {
  return null;
});

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _onlyUnread = false;

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadNotificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Avisos'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: unread > 0
                  ? Badge(
                      label: Text('$unread'),
                      child: const Icon(Icons.notifications_active_outlined),
                    )
                  : const Icon(Icons.notifications_none),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Todos'),
                  selected: !_onlyUnread,
                  onSelected: (_) => setState(() => _onlyUnread = false),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text('No leídos ($unread)'),
                  selected: _onlyUnread,
                  onSelected: (_) => setState(() => _onlyUnread = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: notifications.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Error: $error')),
              data: (items) {
                final visible = _onlyUnread
                    ? items.where((item) => !item.isRead).toList()
                    : items;
                if (visible.isEmpty) {
                  return Center(
                    child: Text(
                      _onlyUnread
                          ? 'No tienes avisos sin leer.'
                          : 'No tienes avisos.',
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = visible[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          item.isRead
                              ? Icons.notifications_none
                              : Icons.notifications_active,
                        ),
                        title: Text(item.title),
                        subtitle: Text(item.message),
                        trailing: item.isRead
                            ? Text(item.type?.label ?? '')
                            : const Badge(
                                label: Text('Nuevo'),
                                child: Icon(Icons.circle, size: 8),
                              ),
                        onTap: () => _open(item),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _open(AppNotification notification) async {
    await ref.read(markNotificationReadProvider)(notification.id);
    if (!mounted) return;

    final handler = ref.read(notificationTapHandlerProvider);
    if (handler != null) {
      handler(context, notification);
      return;
    }

    final targetId = notification.targetId;
    if (targetId != null && targetId.isNotEmpty) {
      context.push(AppRoutes.rentalDetailId(targetId));
      return;
    }
    context.go(AppRoutes.home);
  }
}
