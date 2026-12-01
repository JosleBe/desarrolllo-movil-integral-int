import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/report.dart';
import '../domain/report_repository.dart';
import 'providers/report_providers.dart';
import '../../../core/widgets/text_input_dialog.dart';

Future<void> showReportDialog({
  required BuildContext context,
  required WidgetRef ref,
  required ReportType type,
  required String targetId,
  required String targetLabel,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final reason = await showTextInputDialog(
    context: context,
    title: 'Reportar ${type.label.toLowerCase()}',
    message: Text(targetLabel),
    label: 'Motivo del reporte',
    autofocus: true,
    maxLines: 3,
    maxLength: 500,
    confirmLabel: 'Enviar reporte',
  );
  if (reason == null) return;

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
