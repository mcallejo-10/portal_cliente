import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/repositories/auth_repository.dart';
import 'package:portal_cliente/repositories/profile_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';

const _verified = AuthUser(email: 'ana@example.com', emailVerified: true);
const _unverified = AuthUser(email: 'ana@example.com', emailVerified: false);

const _profile = PortalProfile(
  email: 'ana@example.com',
  role: UserRole.cliente,
  client: PortalClient(
    nif: 'B12345678',
    name: 'Ana SL',
    status: ClientStatus.activo,
    address: '',
  ),
  managerEmail: 'gestor@example.com',
  memberSince: '',
  lastLoginAt: '',
);

ApiException _apiError(ApiErrorCode code) =>
    ApiException('mensaje', ApiError(code: code, message: 'mensaje'));

/// Firebase falso. [currentUser] es la sesión guardada en el móvil.
class FakeAuthRepository implements AuthRepository {
  @override
  AuthUser? currentUser;

  /// Quién entra al hacer login.
  AuthUser signInUser = _verified;
  AuthException? signInError;
  AuthException? signOutError;
  int signOutCalls = 0;
  final List<String> resetEmails = [];

  @override
  Future<AuthUser> signIn(String email, String password) async {
    if (signInError != null) throw signInError!;
    return currentUser = signInUser;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (signOutError != null) throw signOutError!;
    currentUser = null;
  }

  @override
  Future<void> sendPasswordReset(String email) async => resetEmails.add(email);

  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async => 'token';
}

class FakeProfileRepository implements ProfileRepository {
  Future<PortalProfile> Function() profileAnswer = () async => _profile;
  Future<PortalProfile> Function() registerAnswer = () async => _profile;
  int profileCalls = 0;
  final List<String> inviteCodes = [];

  @override
  Future<PortalProfile> getProfile() {
    profileCalls++;
    return profileAnswer();
  }

  @override
  Future<PortalProfile> registerClient(String inviteCode) {
    inviteCodes.add(inviteCode);
    return registerAnswer();
  }
}

void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profiles;
  late int signedOutCalls;
  late SessionProvider session;

  setUp(() {
    auth = FakeAuthRepository();
    profiles = FakeProfileRepository();
    signedOutCalls = 0;
    session = SessionProvider(
      auth,
      profiles,
      onSignedOut: () => signedOutCalls++,
    );
  });

  Future<void> signIn() => session.signIn('ana@example.com', 'secreta');

  void expectNoAccess(SessionStatus status) {
    expect(session.status, status);
    expect(session.profile, isNull);
  }

  group('al abrir la app', () {
    test('sin sesión guardada va al login sin llamar a la API', () async {
      await session.start();

      expectNoAccess(SessionStatus.signedOut);
      expect(profiles.profileCalls, 0);
    });

    test('con el correo sin verificar no entra', () async {
      auth.currentUser = _unverified;
      await session.start();

      expectNoAccess(SessionStatus.signedOut);
      expect(profiles.profileCalls, 0);
    });

    test('con sesión guardada carga el perfil y entra', () async {
      auth.currentUser = _verified;
      final statuses = <SessionStatus>[];
      session.addListener(() => statuses.add(session.status));

      await session.start();

      expect(statuses, [SessionStatus.loading, SessionStatus.active]);
      expect(session.profile, _profile);
    });
  });

  group('login', () {
    test('correcto: carga el perfil y entra', () async {
      await signIn();

      expect(session.status, SessionStatus.active);
      expect(session.profile, _profile);
    });

    test('contraseña incorrecta: el error llega a la pantalla', () async {
      auth.signInError = AuthException.fromCode('wrong-password');

      await expectLater(signIn(), throwsA(isA<AuthException>()));
      expect(session.status, isNot(SessionStatus.active));
      expect(profiles.profileCalls, 0);
    });

    test('correo sin verificar: cierra la sesión de Firebase', () async {
      auth.signInUser = _unverified;

      await expectLater(
        signIn(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'email-not-verified',
          ),
        ),
      );
      expect(auth.currentUser, isNull);
      expect(profiles.profileCalls, 0);
    });
  });

  group('la API decide quién entra', () {
    for (final (code, status) in [
      (ApiErrorCode.accountPending, SessionStatus.pendingInvite),
      (ApiErrorCode.accountDisabled, SessionStatus.blocked),
      (ApiErrorCode.forbidden, SessionStatus.blocked),
      (ApiErrorCode.networkError, SessionStatus.error),
      (ApiErrorCode.timeout, SessionStatus.error),
      (ApiErrorCode.internalError, SessionStatus.error),
      (ApiErrorCode.unknown, SessionStatus.error),
    ]) {
      test('${code.name} → ${status.name}, sin perfil', () async {
        profiles.profileAnswer = () async => throw _apiError(code);
        await signIn();

        expectNoAccess(status);
        // La sesión de Firebase sigue: no hay que volver a escribir la clave.
        expect(auth.signOutCalls, 0);
      });
    }

    for (final code in [
      ApiErrorCode.authRequired,
      ApiErrorCode.authInvalid,
      ApiErrorCode.authExpired,
    ]) {
      test('${code.name} → cierra la sesión y vacía los datos', () async {
        profiles.profileAnswer = () async => throw _apiError(code);
        await signIn();

        expectNoAccess(SessionStatus.signedOut);
        expect(auth.currentUser, isNull);
        expect(signedOutCalls, 1);
      });
    }

    test('si falla al pedir el token, muestra el error', () async {
      profiles.profileAnswer = () async =>
          throw AuthException.fromCode('network-request-failed');
      await signIn();

      expectNoAccess(SessionStatus.error);
      expect(session.errorMessage, contains('Sin conexión'));
    });

    test('reintentar tras un error entra si ya funciona', () async {
      profiles.profileAnswer = () async =>
          throw _apiError(ApiErrorCode.networkError);
      await signIn();
      expect(session.errorMessage, 'mensaje');

      profiles.profileAnswer = () async => _profile;
      await session.retry();

      expect(session.status, SessionStatus.active);
      expect(session.profile, _profile);
    });
  });

  group('código de invitación', () {
    setUp(() async {
      profiles.profileAnswer = () async =>
          throw _apiError(ApiErrorCode.accountPending);
      await signIn();
    });

    test('válido: activa la cuenta y entra', () async {
      await session.submitInviteCode('ABC123');

      expect(profiles.inviteCodes, ['ABC123']);
      expect(session.status, SessionStatus.active);
      expect(session.profile, _profile);
    });

    test('no válido: sigue pidiendo el código', () async {
      profiles.registerAnswer = () async =>
          throw _apiError(ApiErrorCode.forbidden);

      await expectLater(
        session.submitInviteCode('MAL'),
        throwsA(isA<ApiException>()),
      );
      expectNoAccess(SessionStatus.pendingInvite);
    });

    test('si se cambia de cuenta mientras se activa, no entra', () async {
      final pending = Completer<PortalProfile>();
      profiles.registerAnswer = () => pending.future;
      final submit = session.submitInviteCode('ABC123');

      await session.signOut(); // Botón "Usar otra cuenta".
      pending.complete(_profile);
      await submit;

      expectNoAccess(SessionStatus.signedOut);
    });
  });

  group('cerrar sesión', () {
    test('borra el perfil y avisa para vaciar el resto', () async {
      await signIn();
      late PortalProfile? profileWhenNotified;
      session.addListener(() => profileWhenNotified = session.profile);

      await session.signOut();

      expectNoAccess(SessionStatus.signedOut);
      expect(auth.currentUser, isNull);
      expect(signedOutCalls, 1);
      expect(profileWhenNotified, isNull);
    });

    test('si Firebase falla, la sesión sigue abierta y completa', () async {
      await signIn();
      auth.signOutError = AuthException.fromCode('unknown');

      await expectLater(session.signOut(), throwsA(isA<AuthException>()));

      expect(session.status, SessionStatus.active);
      expect(session.profile, _profile);
      expect(signedOutCalls, 0);
    });

    test('token caducado y Firebase falla: va al login igualmente', () async {
      auth.currentUser = _verified;
      auth.signOutError = AuthException.fromCode('unknown');
      profiles.profileAnswer = () async =>
          throw _apiError(ApiErrorCode.authExpired);

      await session.start();

      expectNoAccess(SessionStatus.signedOut);
      expect(signedOutCalls, 1);
    });
  });

  test('sendPasswordReset pasa el correo a Firebase', () async {
    await session.sendPasswordReset('ana@example.com');

    expect(auth.resetEmails, ['ana@example.com']);
  });
}
