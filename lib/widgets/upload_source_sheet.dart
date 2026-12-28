import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/styles/app_styles.dart';

/// De dónde sale la factura que se va a subir.
enum UploadSource { camera, gallery, pdf }

/// Abre la hoja inferior para elegir el origen de la factura. Devuelve la
/// opción elegida, o `null` si el usuario la cierra sin elegir.
Future<UploadSource?> showUploadSourceSheet(BuildContext context) {
  return showModalBottomSheet<UploadSource>(
    context: context,
    builder: (context) => const _UploadSourceSheet(),
  );
}

class _UploadSourceSheet extends StatelessWidget {
  const _UploadSourceSheet();

  @override
  Widget build(BuildContext context) {
    // SafeArea: que la última opción no quede bajo la barra de gestos.
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppStyles.spacing8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppStyles.spacing16,
                vertical: AppStyles.spacing8,
              ),
              child: Text('Subir factura', style: AppStyles.subheadingStyle),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Hacer foto'),
              onTap: () => Navigator.pop(context, UploadSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(context, UploadSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Elegir un PDF'),
              onTap: () => Navigator.pop(context, UploadSource.pdf),
            ),
          ],
        ),
      ),
    );
  }
}
