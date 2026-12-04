import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/config/ambiente.dart';
import '../../../core/config/diagnostico.dart';
import '../../../core/config/logger_seguro.dart';

class PanelModosPage extends StatefulWidget {
  const PanelModosPage({super.key});

  @override
  State<PanelModosPage> createState() => _PanelModosPageState();
}

class _PanelModosPageState extends State<PanelModosPage> {
  List<String> _eventos = const <String>[];
  ResultadoDiagnostico? _resultado;

  void _simularLogs() {
    final eventos = <String>[
      LoggerSeguro.redactar('Correo demo@utez.edu.mx'),
      LoggerSeguro.redactar(
        'authorization=Bearer eyJhbGciOi.eyJzdWI.iOiJIUzI1',
      ),
      LoggerSeguro.redactar('password=demo1234'),
    ];
    LoggerSeguro.debug('Correo demo@utez.edu.mx', tag: 'DEMO');
    LoggerSeguro.info(
      'authorization=Bearer eyJhbGciOi.eyJzdWI.iOiJIUzI1',
      tag: 'DEMO',
    );
    LoggerSeguro.error('password=demo1234', tag: 'DEMO');
    setState(() => _eventos = eventos);
  }

  void _provocarFallo() {
    final resultado = Diagnostico.ejecutarCiclo();
    LoggerSeguro.info('Ciclo de diagnóstico completado', tag: 'DEMO');
    setState(() => _resultado = resultado);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resultado = _resultado;

    return Scaffold(
      appBar: AppBar(title: const Text('Panel de modos')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: Ambiente.color.withValues(alpha: 0.14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Ambiente.color,
                          foregroundColor: scheme.onPrimary,
                          child: const Icon(Icons.tune),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ambiente ${Ambiente.nombre.toUpperCase()}',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 4),
                              const Text('API base: ${Ambiente.apiBase}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _Seccion(
                  titulo: 'Banderas de compilación',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _DetalleFlag(
                        etiqueta: 'AMBIENTE',
                        valor: Ambiente.nombre,
                      ),
                      const _DetalleFlag(
                        etiqueta: 'kDebugMode',
                        valor: '$kDebugMode',
                      ),
                      const _DetalleFlag(
                        etiqueta: 'kProfileMode',
                        valor: '$kProfileMode',
                      ),
                      const _DetalleFlag(
                        etiqueta: 'kReleaseMode',
                        valor: '$kReleaseMode',
                      ),
                      const _DetalleFlag(
                        etiqueta: 'logsVerbosos',
                        valor: '${Ambiente.logsVerbosos}',
                      ),
                      const _DetalleFlag(
                        etiqueta: 'mostrarBanner',
                        valor: '${Ambiente.mostrarBanner}',
                      ),
                      _DetalleFlag(
                        etiqueta: 'LoggerSeguro',
                        valor: LoggerSeguro.habilitado
                            ? 'activo'
                            : 'silenciado',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Seccion(
                  titulo: 'Experimentos',
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: _simularLogs,
                        icon: const Icon(Icons.article_outlined),
                        label: const Text('Simular logs seguros'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _provocarFallo,
                        icon: const Icon(Icons.bug_report_outlined),
                        label: const Text('Provocar fallo controlado'),
                      ),
                    ],
                  ),
                ),
                if (_eventos.isNotEmpty) const SizedBox(height: 16),
                if (_eventos.isNotEmpty)
                  _Seccion(
                    titulo: 'Logs simulados (salida redactada)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final evento in _eventos)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(evento),
                          ),
                      ],
                    ),
                  ),
                if (resultado != null) const SizedBox(height: 16),
                if (resultado != null)
                  _Seccion(
                    titulo: 'Ciclo reproducción → diagnóstico → corrección',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Paso(
                          titulo: 'Reproducción',
                          detalle: resultado.reproduccion,
                        ),
                        _Paso(
                          titulo: 'Diagnóstico',
                          detalle: resultado.diagnostico,
                        ),
                        _Paso(
                          titulo: 'Corrección',
                          detalle: resultado.correccion,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.child});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _DetalleFlag extends StatelessWidget {
  const _DetalleFlag({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(etiqueta, style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(width: 12),
          Text(
            valor,
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({required this.titulo, required this.detalle});

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 2),
          Text(detalle),
        ],
      ),
    );
  }
}
