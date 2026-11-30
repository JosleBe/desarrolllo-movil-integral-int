import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/report.dart';
import '../domain/report_repository.dart';
import 'providers/report_providers.dart';

Future<void> showReportDialog({
  required BuildContext context,
  required WidgetRef ref,
  required ReportType type,
  required String targetId,
  required String targetLabel,
}) async {
  final controller = TextEditingController();
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Reportar ${type.label.toLowerCase()}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(targetLabel),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Motivo del reporte',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Enviar reporte'),
        ),
      ],
    ),
  );
  final reason = controller.text;
  controller.dispose();
  if (confirmed != true) return;

  try {
    await ref
        .read(reportActionsProvider)
        .submit(
          type: type,
          targetId: targetId,
          targetLabel: targetLabel,
          reason: reason,
        );
    messenger.showSnackBar(
      const SnackBar(content: Text('Reporte enviado a moderación')),
    );
  } on ReportException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No se pudo enviar el reporte')),
    );
  }
}
