import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// Pantalla de carga. Solo dibuja el logo: no decide nada ni navega.
/// El AuthGate la muestra mientras la sesión está en `loading`.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/logo_Daniel.png',
              height: AppStyles.splashScreenLogoHeight,
              width: AppStyles.splashScreenLogoWidth,
            ),
            const Text('PORTAL CLIENTE', style: AppStyles.bodySmall),
            AppStyles.mediumSeparator,
            const Text('Cargando...', style: AppStyles.bodySmall),
          ],
        ),
      ),
    );
  }
}
