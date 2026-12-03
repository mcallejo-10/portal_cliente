import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// Vistas de estado reutilizables (carga, error y vacío) para todas las
/// pantallas con datos de la API.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _StatusIcon(
              icon: Icons.error_outline,
              background: AppStyles.backgroundError,
              color: AppStyles.errorColor,
            ),
            AppStyles.mediumSeparator,
            Text(
              message,
              style: AppStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            AppStyles.mediumSeparator,
            OutlinedButton(
              style: AppStyles.secondaryButtonStyle,
              onPressed: onRetry,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StatusIcon(
              icon: icon,
              background: AppStyles.iconBackground,
              color: AppStyles.iconActive,
            ),
            AppStyles.mediumSeparator,
            Text(
              title,
              style: AppStyles.subheadingStyle,
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              AppStyles.smallSeparator,
              Text(
                subtitle!,
                style: AppStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Icono grande dentro de un círculo de color, como en AccountBlockedScreen.
class _StatusIcon extends StatelessWidget {
  const _StatusIcon({
    required this.icon,
    required this.background,
    required this.color,
  });

  final IconData icon;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppStyles.spacing16),
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: AppStyles.statusIconSize, color: color),
    );
  }
}
