import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/account.dart';
import 'providers/account_providers.dart';

/// Sesiones activas y cierre remoto (HU-30).
class SessionsPage extends ConsumerWidget {
  const SessionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Sesiones activas')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No hay sesiones activas.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) =>
                _SessionTile(session: items[index]),
          );
        },
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.session});

  final ActiveSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: Icon(
          session.isCurrent ? Icons.phone_android : Icons.devices_other,
        ),
        title: Text(
          session.device,
          style: TextStyle(fontWeight: session.isCurrent ? FontWeight.bold : null),
        ),
        subtitle: Text(
          session.isCurrent
              ? 'Este dispositivo · último acceso ${_date(session.lastAccessAt)}'
              : 'Último acceso ${_date(session.lastAccessAt)}',
        ),
        trailing: session.isCurrent
            ? const Chip(label: Text('Actual'))
            : IconButton(
                tooltip: 'Cerrar sesión',
                icon: const Icon(Icons.logout),
                onPressed: () => _revoke(context, ref),
              ),
      ),
    );
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(accountActionsProvider).revokeSession(session.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Sesión cerrada de forma remota')),
      );
    } on Exception catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('AuthException: ', '')),
        ),
      );
    }
  }

  static String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/'
      '${value.year} ${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
