import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/screens/account_blocked_screen.dart';
import 'package:portal_cliente/screens/home_screen.dart';
import 'package:portal_cliente/screens/invite_code_screen.dart';
import 'package:portal_cliente/screens/login_screen.dart';
import 'package:portal_cliente/screens/splash_screen.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:provider/provider.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    return switch (session.status) {
      SessionStatus.loading => const SplashScreen(),
      SessionStatus.signedOut => const LoginScreen(),
      SessionStatus.active => const HomeScreen(),
      SessionStatus.pendingInvite => const InviteCodeScreen(),
      SessionStatus.blocked => const AccountBlockedScreen(),
      SessionStatus.error => _Placeholder(
        session.errorMessage ?? 'Ha ocurrido un error',
        showRetry: true,
      ),
    };
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.message, {this.showRetry = false});
  final String message;
  final bool showRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            AppStyles.mediumSeparator,
            if (showRetry)
              ElevatedButton(
                onPressed: () => context.read<SessionProvider>().retry(),
                child: const Text('Reintentar'),
              ),
            TextButton(
              onPressed: () => context.read<SessionProvider>().signOut(),
              child: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
