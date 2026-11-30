import 'package:flutter/material.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:provider/provider.dart';

class InviteCodeScreen extends StatefulWidget {
  const InviteCodeScreen({super.key});

  @override
  State<InviteCodeScreen> createState() => _InviteCodeScreenState();
}

class _InviteCodeScreenState extends State<InviteCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Introduce el código de invitación')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _codeController,
                decoration: const InputDecoration(
                  labelText: 'Código de invitación',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Por favor, introduce el código de invitación';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: const Text('Enviar'),
              ),
              // Sin esto, quien entra con el correo equivocado se queda
              // atrapado en esta pantalla.
              TextButton(
                onPressed: () => context.read<SessionProvider>().signOut(),
                child: const Text('Usar otra cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await context.read<SessionProvider>().submitInviteCode(
        _codeController.text.trim(),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _showMessage(_messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Traduce el error de la API a un texto para el cliente. FORBIDDEN agrupa
  /// varios casos (código inválido, caducado o ya usado) que el cliente no
  /// puede distinguir, así que el mensaje le dice qué hacer.
  String _messageFor(ApiException e) => switch (e.error.code) {
    ApiErrorCode.forbidden =>
      'El código no es válido, ha caducado o ya se ha usado. '
          'Revísalo o pide uno nuevo a tu gestoría.',
    ApiErrorCode.rateLimited =>
      'Demasiados intentos. Espera unos minutos y vuelve a probar.',
    ApiErrorCode.networkError || ApiErrorCode.timeout => e.message,
    _ => 'No se ha podido activar la cuenta. Inténtalo de nuevo.',
  };

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}
