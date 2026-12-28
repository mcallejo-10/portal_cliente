import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// Tarjeta blanca con un título pequeño opcional. Agrupa los datos de una
/// sección en el perfil y en el detalle de factura.
class SectionCard extends StatelessWidget {
  final String? title;
  final Widget child;

  const SectionCard({super.key, this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: AppStyles.cardShape,
      elevation: AppStyles.cardElevation,
      margin: EdgeInsets.zero,
      // Recorta el efecto de pulsación del ExpansionTile en las esquinas.
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: AppStyles.smallCardContentPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Text(title!, style: AppStyles.labelStyle),
              AppStyles.tinySeparator,
            ],
            child,
          ],
        ),
      ),
    );
  }
}
