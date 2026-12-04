import 'package:flutter/material.dart';

/// Muestra un diálogo con un campo de texto (motivos, respuestas, reportes).
///
/// Devuelve el texto escrito al confirmar o `null` si se canceló. El
/// diálogo es dueño de su [TextEditingController] y lo libera al salir del
/// árbol, después de la animación de cierre: liberarlo justo al regresar de
/// `showDialog` rompe el campo mientras el diálogo todavía se desvanece.
Future<String?> showTextInputDialog({
  required BuildContext context,
  required String title,
  required String label,
  required String confirmLabel,
  String cancelLabel = 'Cancelar',
  Widget? message,
  int maxLines = 1,
  int? maxLength,
  bool autofocus = false,
  bool destructive = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: title,
      label: label,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      message: message,
      maxLines: maxLines,
      maxLength: maxLength,
      autofocus: autofocus,
      destructive: destructive,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.message,
    required this.maxLines,
    required this.maxLength,
    required this.autofocus,
    required this.destructive,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String cancelLabel;
  final Widget? message;
  final int maxLines;
  final int? maxLength;
  final bool autofocus;
  final bool destructive;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[
            widget.message!,
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: widget.autofocus,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            decoration: InputDecoration(
              labelText: widget.label,
              alignLabelWithHint: widget.maxLines > 1,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
