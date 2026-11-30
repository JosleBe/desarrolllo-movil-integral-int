import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef CameraStatusReader = Future<PermissionStatus> Function();
typedef CameraPermissionRequester = Future<PermissionStatus> Function();
typedef AppSettingsOpener = Future<bool> Function();
typedef QrScannerBuilder = Widget Function(ValueChanged<String> onCode);
typedef ConnectivityReader = Future<List<ConnectivityResult>> Function();

class QrCameraPage extends StatefulWidget {
  const QrCameraPage({
    super.key,
    this.statusReader,
    this.permissionRequester,
    this.appSettingsOpener,
    this.scannerBuilder,
    this.connectivityReader,
    this.preferences,
  });

  final CameraStatusReader? statusReader;
  final CameraPermissionRequester? permissionRequester;
  final AppSettingsOpener? appSettingsOpener;
  final QrScannerBuilder? scannerBuilder;
  final ConnectivityReader? connectivityReader;
  final Future<SharedPreferences>? preferences;

  @override
  State<QrCameraPage> createState() => _QrCameraPageState();
}

class _QrCameraPageState extends State<QrCameraPage> {
  static const _explanationKey = 'qr_camera_explanation_seen';

  late final CameraStatusReader _statusReader =
      widget.statusReader ?? () => Permission.camera.status;
  late final CameraPermissionRequester _requester =
      widget.permissionRequester ?? () => Permission.camera.request();
  late final AppSettingsOpener _opener =
      widget.appSettingsOpener ?? openAppSettings;
  late final ConnectivityReader _connectivityReader =
      widget.connectivityReader ?? () => Connectivity().checkConnectivity();
  late final Future<SharedPreferences> _preferencesFuture =
      widget.preferences ?? SharedPreferences.getInstance();

  MobileScannerController? _controller;
  bool _loading = true;
  bool _explained = false;
  bool _granted = false;
  bool _denied = false;
  bool _offline = false;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<SharedPreferences?> _safePreferences() async {
    try {
      return await _preferencesFuture;
    } catch (_) {
      return null;
    }
  }

  Future<void> _initialize() async {
    final prefs = await _safePreferences();
    final alreadyDenied = await _statusReader();
    final seen = prefs?.getBool(_explanationKey) ?? false;
    if (!mounted) return;

    setState(() {
      _explained = seen || alreadyDenied.isGranted;
      _granted = alreadyDenied.isGranted;
      _denied = alreadyDenied.isPermanentlyDenied;
    });
    _readConnectivity();
    if (_granted) {
      _ensureController();
      setState(() => _loading = false);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _readConnectivity() async {
    try {
      final results = await _connectivityReader();
      if (!mounted) return;
      setState(() => _offline = results.contains(ConnectivityResult.none));
    } catch (_) {
      if (mounted) setState(() => _offline = false);
    }
  }

  void _ensureController() {
    if (widget.scannerBuilder != null || _controller != null) return;
    _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  }

  Future<void> _continue() async {
    final prefs = await _safePreferences();
    await prefs?.setBool(_explanationKey, true);
    if (!mounted) return;
    setState(() {
      _explained = true;
      _loading = true;
    });
    await _requestPermission();
  }

  Future<void> _requestPermission() async {
    final status = await _requester();
    if (!mounted) return;
    setState(() {
      _granted = status.isGranted;
      _denied = !status.isGranted;
      _loading = false;
    });
    if (_granted) _ensureController();
  }

  Future<void> _openSettingsAndRetry() async {
    await _opener();
    if (!mounted) return;
    await _requestPermission();
  }

  void _onCode(String code) {
    if (_handled || code.trim().isEmpty || !mounted) return;
    _handled = true;
    Navigator.pop(context, code.trim());
  }

  Widget _buildScanner() {
    final builder = widget.scannerBuilder;
    if (builder != null) return builder(_onCode);
    final controller = _controller!;
    return MobileScanner(
      controller: controller,
      onDetect: (capture) {
        final barcode = capture.barcodes.isEmpty ? null : capture.barcodes.first;
        final code = barcode?.rawValue ?? barcode?.displayValue;
        if (code != null) _onCode(code);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Escanear QR')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (!_explained) ...[
                  Icon(Icons.camera_alt_outlined, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    'La cámara se usa únicamente para leer el código QR del '
                    'boleto en Recepción. No se guardan fotos ni se '
                    'comparte la imagen.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _continue,
                    icon: const Icon(Icons.check),
                    label: const Text('Entendido, activar cámara'),
                  ),
                ] else if (_granted) ...[
                  if (_offline)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Sin conexión: el escaneo funciona localmente.',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  SizedBox(height: 420, child: _buildScanner()),
                  const SizedBox(height: 12),
                  const Text(
                    'Apunta la cámara al QR del boleto para validarlo.',
                    textAlign: TextAlign.center,
                  ),
                ] else ...[
                  const Icon(Icons.no_photography_outlined, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    _denied
                        ? 'El permiso está denegado de forma permanente. '
                            'Habilítalo en los ajustes de la aplicación '
                            'para escanear boletos.'
                        : 'El permiso de cámara está denegado. Habilítalo '
                            'para escanear boletos.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _openSettingsAndRetry,
                    icon: const Icon(Icons.settings),
                    label: const Text('Abrir ajustes'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _requestPermission,
                    child: const Text('Intentar de nuevo'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
