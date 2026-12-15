import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// Icono de [color] sobre un círculo del mismo color muy claro. Se usa en las
/// filas del perfil, en las tarjetas del dashboard y en las de facturas.
class IconCircle extends StatelessWidget {
  final IconData icon;
  final Color color;

  const IconCircle(this.icon, {super.key, this.color = AppStyles.primaryColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppStyles.iconCircleSize,
      height: AppStyles.iconCircleSize,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: AppStyles.iconInCircleSize, color: color),
    );
  }
}
