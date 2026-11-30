import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_theme_scope.dart';
import '../domain/report.dart';
import '../domain/report_repository.dart';

class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({required this.type, required this.targetId, super.key});

  final ReportTargetType type;
  final String targetId;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  final _controller = TextEditingController();
  String? _selectedReason;
  bool _sending = false;

  static const _reasons = <String>[
    'Contenido ofensivo',
    'Fraude o estafa',
    'Datos personales',
    'Otro motivo',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppThemeScope(
      child: Scaffold(
        appBar: AppBar(
          title: Text('Reportar ${widget.type.label.toLowerCase()}'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Motivo del reporte',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final reason in _reasons)
                    ChoiceChip(
                      label: Text(reason),
                      selected: _selectedReason == reason,
                      onSelected: _sending
                          ? null
                          : (selected) => setState(
                              () => _selectedReason = selected ? reason : null,
                            ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                enabled: !_sending,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Describe el problema',
                  hintText: 'Cuéntanos qué ocurrió',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: const Icon(Icons.flag_outlined),
                label: Text(_sending ? 'Enviando...' : 'Enviar reporte'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    var reason = _controller.text.trim();
    if (reason.isEmpty && _selectedReason != null) {
      reason = _selectedReason!;
    }
    if (reason.isEmpty) {
      _message('Escribe el motivo del reporte antes de enviarlo');
      return;
    }

    setState(() => _sending = true);
    try {
      final report = await ref.read(submitReportProvider)(
        type: widget.type,
        targetId: widget.targetId,
        reason: reason,
      );
      if (!mounted) return;
      Navigator.of(context).pop<Report>(report);
    } on ReportException catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      _message(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      _message('No se pudo enviar el reporte. Intenta de nuevo.');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}
