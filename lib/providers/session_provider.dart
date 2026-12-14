import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/repositories/auth_repository.dart';
import 'package:portal_cliente/repositories/profile_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';

enum SessionStatus { loading, signedOut, pendingInvite, active, blocked, error }

class SessionProvider extends ChangeNotifier {
  final AuthRepository _authRepository;
  final ProfileRepository _profileRepository;
  SessionProvider(
    this._authRepository,
    this._profileRepository, {
    this.onSignedOut,
  });

  /// Se llama cada vez que la sesión se cierra, sea por el botón o por un
  /// token que ya no vale. En main.dart vacía los demás providers.
  final VoidCallback? onSignedOut;

  SessionStatus _status = SessionStatus.loading;
  PortalProfile? _profile;
  String? _errorMessage;

  SessionStatus get status => _status;
  PortalProfile? get profile => _profile;
  String? get errorMessage => _errorMessage;

  Future<void> _loadProfile() async {
    try {
      _profile = await _profileRepository.getProfile();
      _status = SessionStatus.active;
    } on ApiException catch (e) {
      switch (e.error.code) {
        case ApiErrorCode.accountPending:
          _status = SessionStatus.pendingInvite;
        case ApiErrorCode.accountDisabled:
        case ApiErrorCode.forbidden:
          _status = SessionStatus.blocked;
        case ApiErrorCode.authRequired:
        case ApiErrorCode.authInvalid:
        case ApiErrorCode.authExpired:
          // El ApiClient ya reintentó con token nuevo y sigue fallando:
          // la sesión de Firebase no vale. Volver al login.
          await _authRepository.signOut();
          _setSignedOut();
        default:
          // networkError, timeout, internalError, rateLimited...
          _errorMessage = e.message;
          _status = SessionStatus.error;
      }
    } on AuthException catch (e) {
      // Puede saltar al pedir el token (por ejemplo, sin red).
      _errorMessage = e.message;
      _status = SessionStatus.error;
    }
    notifyListeners();
  }

  Future<void> start() async {
    _status = SessionStatus.loading;
    notifyListeners();

    final user = _authRepository.currentUser;
    if (user == null || !user.emailVerified) {
      _status = SessionStatus.signedOut;
      notifyListeners();
      return;
    }
    await _loadProfile();
  }

  Future<void> signIn(String email, String password) async {
    final user = await _authRepository.signIn(email, password);
    if (!user.emailVerified) {
      await _authRepository.signOut();
      throw const AuthException(
        'email-not-verified',
        'Debes verificar tu correo electrónico antes de entrar. Revisa tu bandeja de entrada.',
      );
    }
    await _loadProfile();
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    _setSignedOut();
    notifyListeners();
  }

  /// Un solo sitio para "la sesión se ha cerrado": borra los datos del
  /// cliente y avisa para que se vacíe todo lo demás.
  void _setSignedOut() {
    _profile = null;
    _errorMessage = null;
    _status = SessionStatus.signedOut;
    onSignedOut?.call();
  }

  Future<void> submitInviteCode(String code) async {
    _profile = await _profileRepository.registerClient(code);
    _status = SessionStatus.active;
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) async {
    await _authRepository.sendPasswordReset(email);
  }

  Future<void> retry() => start();
}
