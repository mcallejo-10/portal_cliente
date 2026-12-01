import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.onAvatarPressed});

  /// Lo pasa HomeScreen: al tocar el avatar, cambia a la pestaña Perfil.
  final VoidCallback? onAvatarPressed;

  @override
  MainScreenState createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PortalAppBar(
        title: 'Inicio',
        onAvatarPressed: widget.onAvatarPressed,
      ),
      body: Center(
        child: Column(children: [Text('Welcome to the Main Screen')]),
      ),
    );
  }
}
