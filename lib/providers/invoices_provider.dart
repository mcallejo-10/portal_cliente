import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';

/// Estado de la primera carga del listado. La carga de la página siguiente va
/// aparte ([InvoicesProvider.isLoadingMore]) porque la lista sigue visible.
/// "Vacío" no tiene valor propio: es `loaded` con `items.isEmpty`.
enum InvoicesState { loading, loaded, error }

class InvoicesProvider extends ChangeNotifier {
  InvoicesProvider(this._repository);

  static const int _pageSize = 20;

  final InvoiceRepository _repository;

  InvoicesState _state = InvoicesState.loading;
  List<InvoiceSummary> _items = [];
  InvoiceFilter _filter = InvoiceFilter.todas;
  String _search = '';
  int _page = 1; // Última página ya cargada.
  int _total = 0;
  bool _isLoadingMore = false;
  String? _errorMessage;

  /// Se incrementa en cada carga desde cero. Si al volver de un `await` ya no
  /// coincide, la respuesta es de una petición vieja y se descarta.
  int _requestId = 0;

  InvoicesState get state => _state;
  List<InvoiceSummary> get items => _items;
  InvoiceFilter get filter => _filter;
  String get search => _search;
  int get total => _total;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _items.length < _total;

  /// Carga la primera página desde cero, mostrando el indicador de carga.
  /// Sirve para abrir la pantalla y para "Reintentar".
  Future<void> load() => _loadFirstPage(showLoading: true);

  /// Recarga la primera página sin vaciar la lista (para `RefreshIndicator`).
  /// Si falla, la lista que ya se veía se queda como estaba.
  Future<void> refresh() => _loadFirstPage(showLoading: false);

  Future<void> setFilter(InvoiceFilter filter) async {
    if (filter == _filter) return;
    _filter = filter;
    await load();
  }

  /// El debounce de 400 ms se hace en la pantalla, no aquí.
  Future<void> setSearch(String text) async {
    final trimmed = text.trim();
    if (trimmed == _search) return;
    _search = trimmed;
    await load();
  }

  Future<void> loadNextPage() async {
    if (_isLoadingMore || !hasMore || _state != InvoicesState.loaded) return;

    final id = _requestId;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.getInvoices(
        tipo: _filter,
        search: _search,
        page: _page + 1,
        pageSize: _pageSize,
      );
      if (id != _requestId) return;
      _items = [..._items, ...result.items];
      _page += 1;
      // Si el servidor devuelve una página vacía, no insistir.
      _total = result.items.isEmpty ? _items.length : result.total;
    } on ApiException {
      // Sin cambiar a error: perderíamos la lista que ya se ve.
      if (id != _requestId) return;
    } on AuthException {
      if (id != _requestId) return;
    }
    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> _loadFirstPage({required bool showLoading}) async {
    final id = ++_requestId;
    _isLoadingMore = false;
    if (showLoading) {
      _state = InvoicesState.loading;
      _items = [];
      _total = 0;
      _page = 1;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final result = await _repository.getInvoices(
        tipo: _filter,
        search: _search,
        page: 1,
        pageSize: _pageSize,
      );
      if (id != _requestId) return;
      _items = result.items;
      _total = result.total;
      _page = 1;
      _errorMessage = null;
      _state = InvoicesState.loaded;
    } on ApiException catch (e) {
      if (id != _requestId) return;
      _fail(e.message, showLoading);
    } on AuthException catch (e) {
      if (id != _requestId) return;
      _fail(e.message, showLoading);
    }
    notifyListeners();
  }

  void _fail(String message, bool showLoading) {
    _errorMessage = message;
    // En un refresh que falla se mantiene la lista visible.
    if (showLoading) _state = InvoicesState.error;
  }

  void clear() {
    _requestId++;
    _items = [];
    _filter = InvoiceFilter.todas;
    _search = '';
    _total = 0;
    _page = 1;
    _isLoadingMore = false;
    _errorMessage = null;
    _state = InvoicesState.loading;
    notifyListeners();
  }
}
