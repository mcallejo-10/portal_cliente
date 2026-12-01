import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';

class DocumentsListScreen extends StatefulWidget {
  const DocumentsListScreen({super.key, this.onAvatarPressed});

  /// Lo pasa HomeScreen: al tocar el avatar, cambia a la pestaña Perfil.
  final VoidCallback? onAvatarPressed;

  @override
  DocumentsListScreenState createState() => DocumentsListScreenState();
}

class DocumentsListScreenState extends State<DocumentsListScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PortalAppBar(
        title: 'Documentos',
        onAvatarPressed: widget.onAvatarPressed,
      ),
      body: Center(child: Text('Documents List')),
    );
  }
}
