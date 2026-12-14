import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/dashboard_model.dart';
import 'package:portal_cliente/repositories/dashboard_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';

enum DashboardState { loading, loaded, error }

class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._repository);

  final DashboardRepository _repository;

  DashboardState _state = DashboardState.loading;
  Dashboard? _dashboard;
  String? _errorMessage;

  /// Se incrementa en cada carga. Si al volver del `await` ya no coincide,
  /// la respuesta es de una petición vieja y se descarta.
  int _requestId = 0;

  DashboardState get state => _state;
  Dashboard? get dashboard => _dashboard;
  String? get errorMessage => _errorMessage;

  Future<void> load() => _load(showLoading: true);

  Future<void> refresh() => _load(showLoading: false);

  Future<void> _load({required bool showLoading}) async {
    final id = ++_requestId;
    if (showLoading) {
      _state = DashboardState.loading;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final result = await _repository.getDashboard();
      if (id != _requestId) return;

      _dashboard = result;
      _state = DashboardState.loaded;
      _errorMessage = null;
    } on ApiException catch (e) {
      if (id != _requestId) return;

      _errorMessage = e.message;
      if (showLoading) _state = DashboardState.error;
    } on AuthException catch (e) {
      if (id != _requestId) return;

      _errorMessage = e.message;
      if (showLoading) _state = DashboardState.error;
    }
    notifyListeners();
  }

  void clear() {
    _requestId++; // Invalidate any ongoing requests
    _dashboard = null;
    _errorMessage = null;
    _state = DashboardState.loading;
    notifyListeners();
  }
}
