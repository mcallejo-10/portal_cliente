import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// Insignia en forma de píldora: texto de [color] sobre un fondo del mismo
/// color muy claro. No sabe de clientes ni de facturas: quien la usa decide
/// el texto y el color.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const StatusBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppStyles.spacing12,
        vertical: AppStyles.spacing4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: AppStyles.labelSmall.copyWith(color: color)),
    );
  }
}
