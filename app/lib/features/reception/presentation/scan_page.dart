import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../rentals/data/mock_rental_repository.dart';
import '../../rentals/presentation/providers/rentals_providers.dart';
import '../domain/qr_validation.dart';
import 'providers/reception_providers.dart';
import 'transaction_page.dart';

/// Escaneo y validación del QR en Recepción (HU-18, HU-51).
///
/// Antes de pedir el permiso de cámara explica para qué se usa (HU-51). Si
/// se niega o bloquea, ofrece abrir los ajustes del sistema y deja el
/// ingreso manual del código como alternativa. Acepta QR de entrega y de
/// devolución; el resultado abre la transacción con el QR ya verificado.
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({this.standalone = false, super.key});

  /// Se abre como pantalla propia (con barra superior) y no como pestaña.
  final bool standalone;

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

enum _CameraState {
  checking,
  explain,
  ready,
  denied,
  permanentlyDenied,
  unsupported,
}

class _ScanPageState extends ConsumerState<ScanPage> {
  final _controller = TextEditingController();
  MobileScannerController? _scanner;
  _CameraState _cameraState = _CameraState.checking;
  bool _validating = false;
  bool _handlingScan = false;
  Duration? _lastLatency;

  bool get _supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (!_supportsCamera) {
      _cameraState = _CameraState.unsupported;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _readStatus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  /// Lee el estado actual sin pedir nada: si ya está concedido abre la
  /// cámara; si no, muestra primero la explicación (HU-51).
  Future<void> _readStatus() async {
    PermissionStatus status;
    try {
      status = await Permission.camera.status;
    } on Exception {
      if (mounted) setState(() => _cameraState = _CameraState.unsupported);
      return;
    }
    if (!mounted) return;
    setState(() {
      if (status.isGranted) {
        _openCamera();
      } else if (status.isPermanentlyDenied || status.isRestricted) {
        _cameraState = _CameraState.permanentlyDenied;
      } else {
        _cameraState = _CameraState.explain;
      }
    });
  }

  Future<void> _request() async {
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() {
      if (status.isGranted) {
        _openCamera();
      } else if (status.isPermanentlyDenied || status.isRestricted) {
        _cameraState = _CameraState.permanentlyDenied;
      } else {
        _cameraState = _CameraState.denied;
      }
    });
  }

  void _openCamera() {
    _scanner ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    );
    _cameraState = _CameraState.ready;
  }

  void _useSamplePayload() {
    final repo = ref.read(rentalRepositoryProvider);
    if (repo is MockRentalRepository) {
      setState(() => _controller.text = repo.seedPickupPayload);
    }
  }

  Future<void> _validate() async {
    final payload = _controller.text.trim();
    if (payload.isEmpty || _validating) return;

    setState(() => _validating = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final watch = Stopwatch()..start();

    final result = await ref
        .read(receptionActionsProvider)
        .validateAny(payload);

    watch.stop();
    if (!mounted) return;
    setState(() {
      _validating = false;
      _lastLatency = watch.elapsed;
    });

    switch (result) {
      case QrValid(:final rental, :final token, :final phase):
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => TransactionPage(
              rentalId: rental.id,
              scannedToken: token,
              scannedPhase: phase,
            ),
          ),
        );
      case QrRejected(:final reason):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: errorColor,
              content: Text('QR rechazado: ${reason.message}'),
            ),
          );
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handlingScan || _validating) return;
    String? code;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        code = value;
        break;
      }
    }
    if (code == null) return;

    _handlingScan = true;
    _controller.text = code;
    try {
      await _validate();
    } finally {
      _handlingScan = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final body = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Escanea el boleto', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Apunta al QR de entrega o de devolución que muestra el '
                  'Rentador.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                _CameraPanel(
                  state: _cameraState,
                  scanner: _scanner,
                  onDetect: _onDetect,
                  onRequest: _request,
                  onRetry: _readStatus,
                  onOpenSettings: openAppSettings,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'o ingresa el código',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  enabled: !_validating,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Contenido del QR',
                    hintText: 'SRUU|...|pickup|...',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _validating ? null : _useSamplePayload,
                    icon: const Icon(Icons.content_paste, size: 18),
                    label: const Text('Usar un QR de ejemplo'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _validating ? null : _validate,
                  icon: _validating
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(_validating ? 'Validando...' : 'Validar QR'),
                ),
                if (_lastLatency != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Última validación: ${_lastLatency!.inMilliseconds} ms',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: widget.standalone
          ? AppBar(title: const Text('Escanear QR'))
          : null,
      body: body,
    );
  }
}

class _CameraPanel extends StatelessWidget {
  const _CameraPanel({
    required this.state,
    required this.scanner,
    required this.onDetect,
    required this.onRequest,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final _CameraState state;
  final MobileScannerController? scanner;
  final void Function(BarcodeCapture) onDetect;
  final VoidCallback onRequest;
  final VoidCallback onRetry;
  final Future<bool> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    switch (state) {
      case _CameraState.checking:
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      case _CameraState.unsupported:
        return const _CameraMessage(
          icon: Icons.no_photography_outlined,
          title: 'Cámara no disponible',
          message:
              'En este dispositivo usa el ingreso manual del código del QR.',
        );
      case _CameraState.explain:
        // HU-51: explicación antes de pedir el permiso.
        return _PermissionCard(
          icon: Icons.photo_camera_outlined,
          title: 'Usaremos la cámara solo para leer el QR',
          message:
              'Con la cámara verificamos el boleto del Rentador en segundos. '
              'No tomamos fotos ni guardamos imágenes.',
          primaryLabel: 'Permitir cámara',
          onPrimary: onRequest,
        );
      case _CameraState.denied:
        return _PermissionCard(
          icon: Icons.no_photography_outlined,
          title: 'Sin permiso de cámara',
          message:
              'Puedes concederlo de nuevo o ingresar el código manualmente.',
          primaryLabel: 'Permitir',
          onPrimary: onRequest,
          secondaryLabel: 'Abrir ajustes',
          onSecondary: onOpenSettings,
          tone: scheme.errorContainer,
          onTone: scheme.onErrorContainer,
        );
      case _CameraState.permanentlyDenied:
        return _PermissionCard(
          icon: Icons.no_photography_outlined,
          title: 'El permiso de cámara está bloqueado',
          message:
              'Habilítalo en los ajustes del sistema para escanear el QR. '
              'También puedes ingresar el código manual.',
          primaryLabel: 'Abrir ajustes',
          onPrimary: onOpenSettings,
          secondaryLabel: 'Ya lo activé',
          onSecondary: () async {
            onRetry();
            return true;
          },
          tone: scheme.errorContainer,
          onTone: scheme.onErrorContainer,
        );
      case _CameraState.ready:
        return AspectRatio(
          aspectRatio: 1.1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: scanner,
                  onDetect: onDetect,
                  errorBuilder: (context, error) => const _CameraMessage(
                    icon: Icons.error_outline,
                    title: 'No pudimos abrir la cámara',
                    message: 'Revisa el permiso o usa el código manual.',
                  ),
                ),
                IgnorePointer(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.62,
                      heightFactor: 0.62,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white, width: 3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.tone,
    this.onTone,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final Future<bool> Function()? onSecondary;
  final Color? tone;
  final Color? onTone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = tone ?? theme.colorScheme.primaryContainer;
    final fg = onTone ?? theme.colorScheme.onPrimaryContainer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, color: fg, size: 40),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(color: fg),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: fg),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
                if (secondaryLabel != null)
                  OutlinedButton(
                    onPressed: onSecondary,
                    child: Text(secondaryLabel!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant, size: 36),
          const SizedBox(height: 8),
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
