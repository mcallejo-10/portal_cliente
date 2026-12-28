import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/widgets/state_views.dart';

/// Foto de una factura o ticket a pantalla completa, con zoom.
class InvoiceImageScreen extends StatelessWidget {
  const InvoiceImageScreen({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documento', style: AppStyles.appBarTitleStyle),
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: SizedBox.expand(
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            semanticLabel: 'Foto del documento',
            errorBuilder: (_, _, _) => const EmptyView(
              title: 'No se puede mostrar la imagen',
              icon: Icons.broken_image_outlined,
            ),
          ),
        ),
      ),
    );
  }
}
