import 'package:flutter/material.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/screens/home_screen.dart';
import 'package:portal_cliente/screens/login_screen.dart';
import 'package:portal_cliente/screens/splash_screen.dart';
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
      SessionStatus.pendingInvite => const LoginScreen(),
      SessionStatus.blocked => const LoginScreen(),
      SessionStatus.error => const LoginScreen(),
    };
  }
}
