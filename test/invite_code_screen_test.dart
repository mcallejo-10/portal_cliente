import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/repositories/auth_repository.dart';
import 'package:portal_cliente/repositories/profile_repository.dart';
import 'package:portal_cliente/screens/invite_code_screen.dart';
import 'package:portal_cliente/services/auth_exception.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends Fake implements AuthRepository {}

/// Falla como cuando no hay red al pedir el token de Firebase.
class _OfflineProfileRepository extends Fake implements ProfileRepository {
  @override
  Future<PortalProfile> registerClient(String inviteCode) async =>
      throw AuthException.fromCode('network-request-failed');
}

void main() {
  testWidgets('un fallo al pedir el token se muestra al cliente', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            SessionProvider(_FakeAuthRepository(), _OfflineProfileRepository()),
        child: const MaterialApp(home: InviteCodeScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'ABC123');
    await tester.ensureVisible(find.text('Activar cuenta').last);
    await tester.tap(find.text('Activar cuenta').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.text('Sin conexión. Revisa tu red e inténtalo de nuevo.'),
      findsOneWidget,
    );
  });
}
