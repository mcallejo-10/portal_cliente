import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/widgets/auth_layout.dart';
import 'package:provider/provider.dart';

/// Se muestra cuando la API responde ACCOUNT_DISABLED o FORBIDDEN.
/// No hay perfil (getProfile ha fallado), así que el texto es genérico.
class AccountBlockedScreen extends StatelessWidget {
  const AccountBlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(AppStyles.spacing16),
              decoration: const BoxDecoration(
                color: AppStyles.backgroundError,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_outline,
                size: AppStyles.statusIconSize,
                color: AppStyles.errorColor,
              ),
            ),
          ),
          AppStyles.mediumSeparator,
          const Text(
            'Cuenta no disponible',
            style: AppStyles.subheadingStyle,
            textAlign: TextAlign.center,
          ),
          AppStyles.tinySeparator,
          const Text(
            'El acceso a tu cuenta está desactivado. '
            'Contacta con tu gestoría para más información.',
            style: AppStyles.bodySmall,
            textAlign: TextAlign.center,
          ),
          AppStyles.mediumSeparator,
          AuthSubmitButton(
            label: 'Cerrar sesión',
            loading: false,
            onPressed: () => context.read<SessionProvider>().signOut(),
          ),
        ],
      ),
    );
  }
}
