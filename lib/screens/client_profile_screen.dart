import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/formatters.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';
import 'package:portal_cliente/widgets/status_badge.dart';
import 'package:portal_cliente/widgets/user_avatar.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/session_provider.dart';
import '../services/auth_exception.dart';

class ClientProfileScreen extends StatefulWidget {
  const ClientProfileScreen({super.key});

  @override
  ClientProfileScreenState createState() => ClientProfileScreenState();
}

class ClientProfileScreenState extends State<ClientProfileScreen> {
  bool _signingOut = false;
  bool _sendingReset = false;

  Future<void> logOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que quieres cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await context.read<SessionProvider>().signOut();
    } on AuthException {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se ha podido cerrar sesión. Inténtalo de nuevo.'),
        ),
      );
    }
  }

  /// Envía el enlace de Firebase para elegir una contraseña nueva (el mismo
  /// que en "Activar cuenta"). La sesión actual sigue abierta.
  Future<void> _changePassword(String email) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: Text(
          'Te enviaremos un enlace a $email para que elijas una contraseña nueva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enviar enlace'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _sendingReset = true);
    try {
      await context.read<SessionProvider>().sendPasswordReset(email);
      if (!mounted) return;
      _showMessage(
        'Te hemos enviado un enlace a tu correo. '
        'Revisa también la carpeta de spam.',
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    } finally {
      // La pantalla sigue visible: hay que desbloquear la fila siempre.
      if (mounted) setState(() => _sendingReset = false);
    }
  }

  /// Abre la app de correo con un mensaje nuevo para el gestor.
  Future<void> _writeToManager(String email) async {
    // Uri(...) codifica los espacios y caracteres raros del asunto.
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': 'Consulta desde el Portal Cliente'},
    );
    final opened = await launchUrl(uri);
    if (!opened && mounted) {
      _showMessage('No se ha podido abrir el correo. Escribe a $email');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<SessionProvider>().profile;

    if (profile == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: const PortalAppBar(title: 'Perfil'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ProfileSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(
                        name: profile.client.name,
                        size: AppStyles.avatarBigSize,
                      ),
                      const SizedBox(width: AppStyles.spacing16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatName(profile.client.name),
                              style: AppStyles.subheadingStyle,
                            ),
                            Text(
                              'NIF: ${profile.client.nif}',
                              style: AppStyles.subheadingBlue,
                            ),
                            AppStyles.tinySeparator,
                            StatusBadge(
                              label: profile.client.status.label,
                              color: profile.client.status.color,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (profile.client.address.isNotEmpty) ...[
                    AppStyles.mediumSeparator,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: AppStyles.inputIconSize,
                          color: AppStyles.iconSecondary,
                        ),
                        const SizedBox(width: AppStyles.spacing8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Domicilio fiscal',
                                style: AppStyles.bodySmall,
                              ),
                              Text(
                                profile.client.address,
                                style: AppStyles.bodyStyle,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            AppStyles.mediumSeparator,
            // Sin correo del gestor no hay a quién escribir: no se muestra.
            if (profile.managerEmail.isNotEmpty) ...[
              _ProfileSection(
                title: 'Tu gestor',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const _IconCircle(Icons.mail_outline),
                  title: const Text('Escríbele a tu gestor'),
                  subtitle: Text(profile.managerEmail),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _writeToManager(profile.managerEmail),
                ),
              ),
              AppStyles.mediumSeparator,
            ],
            _SectionCard(
              child: ExpansionTile(
                // Sin las líneas que ExpansionTile dibuja al abrirse.
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: AppStyles.cardContentPadding,
                childrenPadding: const EdgeInsets.fromLTRB(
                  AppStyles.spacing20,
                  0,
                  AppStyles.spacing20,
                  AppStyles.spacing12,
                ),
                leading: const _IconCircle(Icons.person_outline),
                title: const Text('Tu cuenta', style: AppStyles.subtitleStyle),
                subtitle: Text(profile.email, style: AppStyles.bodySmall),
                children: [
                  _InfoTile(
                    icon: Icons.mail_outline,
                    label: 'Correo electrónico',
                    value: profile.email,
                  ),
                  _InfoTile(
                    icon: Icons.badge_outlined,
                    label: 'NIF',
                    value: profile.client.nif,
                  ),
                  if (profile.client.address.isNotEmpty)
                    _InfoTile(
                      icon: Icons.location_on_outlined,
                      label: 'Domicilio fiscal',
                      value: profile.client.address,
                    ),
                  _InfoTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Cliente desde',
                    value: formatDate(profile.memberSince),
                  ),
                  _InfoTile(
                    icon: Icons.schedule,
                    label: 'Último acceso',
                    value: formatDate(profile.lastLoginAt),
                  ),
                ],
              ),
            ),
            AppStyles.mediumSeparator,
            _SectionCard(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppStyles.spacing20,
                  vertical: AppStyles.spacing8,
                ),
                leading: const _IconCircle(Icons.lock_outline),
                title: const Text('Cambiar contraseña'),
                subtitle: const Text(
                  'Te enviaremos un enlace por correo electrónico',
                ),
                trailing: _sendingReset
                    ? const SizedBox(
                        width: AppStyles.buttonIconSize,
                        height: AppStyles.buttonIconSize,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: _sendingReset
                    ? null
                    : () => _changePassword(profile.email),
              ),
            ),
            AppStyles.bigSeparator,
            SizedBox(
              height: AppStyles.buttonHeight,
              child: FilledButton.icon(
                onPressed: _signingOut ? null : logOut,
                icon: _signingOut
                    ? const SizedBox(
                        width: AppStyles.buttonIconSize,
                        height: AppStyles.buttonIconSize,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout, size: AppStyles.buttonIconSize),
                label: const Text('Cerrar sesión'),
                style: AppStyles.logOutButtonStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta blanca de la pantalla de perfil (forma, sombra y sin margen).
class _SectionCard extends StatelessWidget {
  final Widget child;

  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: AppStyles.cardShape,
      elevation: AppStyles.cardElevation,
      margin: EdgeInsets.zero,
      // Recorta el efecto de pulsación del ExpansionTile en las esquinas.
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _ProfileSection extends StatelessWidget {
  final String? title;
  final Widget child;

  const _ProfileSection({this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      child: Padding(
        padding: AppStyles.cardContentPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Text(title!, style: AppStyles.subtitleStyle),
              AppStyles.smallSeparator,
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Icono azul sobre un círculo azul claro, como en las filas del Figma.
class _IconCircle extends StatelessWidget {
  final IconData icon;

  const _IconCircle(this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppStyles.iconCircleSize,
      height: AppStyles.iconCircleSize,
      decoration: const BoxDecoration(
        color: AppStyles.iconBackground,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: AppStyles.iconInCircleSize,
        color: AppStyles.iconActive,
      ),
    );
  }
}

/// Fila de dato con icono, etiqueta pequeña arriba y valor debajo.
class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      // Sin el padding lateral por defecto (16), para alinear con el título
      // de la tarjeta, que ya tiene el padding de la Card.
      contentPadding: EdgeInsets.zero,
      leading: _IconCircle(icon),
      title: Text(label, style: AppStyles.bodySmall),
      subtitle: Text(value, style: AppStyles.bodyStyle),
    );
  }
}

/// Texto y color de la insignia según el estado del cliente en la gestoría
/// (CLIENTS_REGISTRY.STATUS). La API solo deja entrar a ACTIVO y SEMIACTIVO;
/// el resto se cubre para que el switch sea exhaustivo.
extension ClientStatusUi on ClientStatus {
  String get label => switch (this) {
    ClientStatus.activo => 'Cliente activo',
    ClientStatus.semiactivo => 'Servicio puntual',
    ClientStatus.inactivo => 'Cliente inactivo',
    ClientStatus.unknown => 'Estado desconocido',
  };

  Color get color => switch (this) {
    ClientStatus.activo => AppStyles.successColor,
    ClientStatus.semiactivo => AppStyles.warningColor,
    ClientStatus.inactivo || ClientStatus.unknown => AppStyles.unknownColor,
  };
}
