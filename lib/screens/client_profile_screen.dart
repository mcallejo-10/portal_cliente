import 'package:flutter/material.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';
import 'package:provider/provider.dart';

import '../providers/session_provider.dart';
import '../services/auth_exception.dart';

class ClientProfileScreen extends StatefulWidget {
  const ClientProfileScreen({super.key});

  @override
  ClientProfileScreenState createState() => ClientProfileScreenState();
}

class ClientProfileScreenState extends State<ClientProfileScreen> {
  bool _signingOut = false;

  Future<void> logOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que quieres cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _signingOut = true);
    try {
      if (!mounted) return;
      await context.read<SessionProvider>().signOut();
    } on AuthException {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se ha podido cerrar sesión. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<SessionProvider>().profile;

    return Scaffold(
      appBar: const PortalAppBar(title: 'Perfil'),
      body: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (profile?.email != null)
              Text(
                profile!.email,
                style: AppStyles.bodyStyle,
                textAlign: TextAlign.center,
              ),
            const Spacer(),
            SizedBox(
              height: AppStyles.buttonHeight,
              child: FilledButton.icon(
                onPressed: _signingOut ? null : logOut,
                icon: _signingOut
                    ? const SizedBox(
                        width: AppStyles.buttonIconSize,
                        height: AppStyles.buttonIconSize,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout, size: AppStyles.buttonIconSize),
                label: const Text('Cerrar sesión'),
                style: AppStyles.logOutButtonStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
