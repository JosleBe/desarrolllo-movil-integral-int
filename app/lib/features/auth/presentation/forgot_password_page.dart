import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import 'providers/account_providers.dart';

/// Recuperación de contraseña con token de un solo uso (HU-28).
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _requested = false;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final token = await ref
          .read(accountActionsProvider)
          .requestPasswordReset(_emailController.text);
      if (!mounted) return;
      setState(() {
        _requested = true;
        if (Env.isDev && token.isNotEmpty) _tokenController.text = token;
      });
      _message('Revisa tu correo institucional.');
    } on Exception catch (e) {
      _message(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountActionsProvider).resetPassword(
        email: _emailController.text,
        token: _tokenController.text,
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      _message('Contraseña actualizada. Inicia sesión de nuevo.');
    } on Exception catch (e) {
      _message(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static String _clean(Object error) =>
      error.toString().replaceFirst('AuthException: ', '');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _requested
                          ? 'Ingresa el código y tu nueva contraseña'
                          : 'Te enviaremos un código a tu correo institucional',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      enabled: !_busy && !_requested,
                      decoration: const InputDecoration(
                        labelText: 'Correo institucional',
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (!email.endsWith('@utez.edu.mx')) {
                          return 'Usa tu correo @utez.edu.mx';
                        }
                        return null;
                      },
                    ),
                    if (_requested) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _tokenController,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Código recibido',
                        ),
                        validator: (value) => (value == null || value.isEmpty)
                            ? 'Ingresa el código'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        enabled: !_busy,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Nueva contraseña',
                        ),
                        validator: (value) => (value == null || value.length < 8)
                            ? 'Mínimo 8 caracteres'
                            : null,
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : _requested
                          ? _confirm
                          : _request,
                      child: Text(_requested ? 'Cambiar contraseña' : 'Enviar código'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
