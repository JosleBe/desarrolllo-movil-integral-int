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
/// En Android/iOS pide permiso de cámara y escanea con `mobile_scanner`.
/// Si el permiso se niega se explica qué hacer y queda disponible el
/// ingreso manual del payload como alternativa.
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

enum _CameraState { checking, ready, denied, permanentlyDenied, unsupported }

class _ScanPageState extends ConsumerState<ScanPage> {
  final _controller = TextEditingController();
  MobileScannerController? _scanner;
  _CameraState _cameraState = _CameraState.checking;
  bool _validating = false;
  bool _handlingScan = false;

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
    _scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermission());
  }

  @override
  void dispose() {
    _controller.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  Future<void> _checkPermission({bool request = true}) async {
    final status = request
        ? await Permission.camera.request()
        : await Permission.camera.status;
    if (!mounted) return;
    setState(() {
      if (status.isGranted) {
        _cameraState = _CameraState.ready;
      } else if (status.isPermanentlyDenied) {
        _cameraState = _CameraState.permanentlyDenied;
      } else {
        _cameraState = _CameraState.denied;
      }
    });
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

    final result = await ref
        .read(receptionActionsProvider)
        .validatePickup(payload);

    if (!mounted) return;
    setState(() => _validating = false);

    switch (result) {
      case QrValid(:final rental):
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => TransactionPage(rentalId: rental.id),
          ),
        );
      case QrRejected(:final reason):
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Escanea o ingresa el código del boleto',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  _CameraPanel(
                    state: _cameraState,
                    scanner: _scanner,
                    onDetect: _onDetect,
                    onRetry: () => _checkPermission(request: false),
                    onRequest: () => _checkPermission(),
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
                  TextButton.icon(
                    onPressed: _validating ? null : _useSamplePayload,
                    icon: const Icon(Icons.content_paste, size: 18),
                    label: const Text('Usar un QR de ejemplo'),
                  ),
                  const SizedBox(height: 16),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraPanel extends StatelessWidget {
  const _CameraPanel({
    required this.state,
    required this.scanner,
    required this.onDetect,
    required this.onRetry,
    required this.onRequest,
    required this.onOpenSettings,
  });

  final _CameraState state;
  final MobileScannerController? scanner;
  final void Function(BarcodeCapture) onDetect;
  final VoidCallback onRetry;
  final VoidCallback onRequest;
  final Future<bool> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
      case _CameraState.denied:
      case _CameraState.permanentlyDenied:
        final permanent = state == _CameraState.permanentlyDenied;
        return Card(
          color: theme.colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(
                  Icons.no_photography_outlined,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(height: 8),
                Text(
                  permanent
                      ? 'El permiso de cámara está bloqueado.'
                      : 'Necesitamos permiso para usar la cámara.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  permanent
                      ? 'Habilítalo en los ajustes del sistema para escanear '
                            'el QR. También puedes ingresar el código manual.'
                      : 'Puedes concederlo de nuevo o ingresar el código '
                            'manualmente.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: permanent ? onRetry : onRequest,
                      child: Text(permanent ? 'Reintentar' : 'Permitir'),
                    ),
                    OutlinedButton(
                      onPressed: onOpenSettings,
                      child: const Text('Abrir ajustes'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case _CameraState.ready:
        return AspectRatio(
          aspectRatio: 1.25,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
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
                  child: Container(
                    margin: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white70, width: 3),
                      borderRadius: BorderRadius.circular(12),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.outline),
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
