import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';

InvoiceSummary _invoice(String id) => InvoiceSummary(
  id: id,
  type: InvoiceType.recibida,
  issueDate: '2026-01-15',
  number: 'F-$id',
  counterparty: const Counterparty(name: 'Proveedor SL', nif: 'B12345678'),
  base: 100,
  vat: 21,
  irpf: 0,
  total: 121,
  currency: 'EUR',
  status: InvoiceStatus.revisado,
  hasPdf: true,
);

/// Repository falso: `total` facturas repartidas en páginas. Cada llamada se
/// guarda en [calls] y puede esperar a un [gate] para simular respuestas lentas.
class FakeInvoiceRepository implements InvoiceRepository {
  FakeInvoiceRepository({this.total = 45});

  int total;
  bool fail = false;
  final List<({InvoiceFilter tipo, String search, int page})> calls = [];
  Future<void> Function()? beforeAnswer;

  @override
  Future<InvoiceDetail> getInvoice(String invoiceId) =>
      throw UnimplementedError();

  @override
  Future<InvoiceFile> getInvoiceFile(String invoiceId) =>
      throw UnimplementedError();

  @override
  Future<InvoicePage> getInvoices({
    InvoiceFilter tipo = InvoiceFilter.todas,
    String search = '',
    int page = 1,
    int pageSize = 20,
    String? dateFrom,
    String? dateTo,
  }) async {
    calls.add((tipo: tipo, search: search, page: page));
    await beforeAnswer?.call();
    if (fail) {
      throw ApiException(
        'Sin conexión',
        const ApiError(
          code: ApiErrorCode.networkError,
          message: 'Sin conexión',
        ),
      );
    }
    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, total);
    final items = [
      for (var i = start; i < end; i++) _invoice('$tipo-$search-$i'),
    ];
    return InvoicePage(
      items: items,
      page: page,
      pageSize: pageSize,
      total: total,
    );
  }

  @override
  Future<UploadResult> uploadInvoice({
    required String fileName,
    required String mimeType,
    required String contentBase64,
  }) => throw UnimplementedError();

  @override
  Future<UploadStatusResult> getUploadStatus(String uploadId) =>
      throw UnimplementedError();
}

void main() {
  group('InvoicesProvider', () {
    test('load llena la primera página y deja el estado en loaded', () async {
      final provider = InvoicesProvider(FakeInvoiceRepository());

      await provider.load();

      expect(provider.state, InvoicesState.loaded);
      expect(provider.items, hasLength(20));
      expect(provider.total, 45);
      expect(provider.hasMore, isTrue);
    });

    test('loadNextPage añade páginas hasta llegar al total', () async {
      final provider = InvoicesProvider(FakeInvoiceRepository());
      await provider.load();

      await provider.loadNextPage();
      expect(provider.items, hasLength(40));
      expect(provider.hasMore, isTrue);

      await provider.loadNextPage();
      expect(provider.items, hasLength(45));
      expect(provider.hasMore, isFalse);
    });

    test('loadNextPage no pide nada si ya no hay más', () async {
      final repository = FakeInvoiceRepository(total: 5);
      final provider = InvoicesProvider(repository);
      await provider.load();

      await provider.loadNextPage();

      expect(repository.calls, hasLength(1));
    });

    test('lista vacía: loaded con items vacío', () async {
      final provider = InvoicesProvider(FakeInvoiceRepository(total: 0));

      await provider.load();

      expect(provider.state, InvoicesState.loaded);
      expect(provider.items, isEmpty);
    });

    test('setFilter reinicia a la página 1 con el filtro nuevo', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);
      await provider.load();
      await provider.loadNextPage();

      await provider.setFilter(InvoiceFilter.emitidas);

      expect(repository.calls.last.tipo, InvoiceFilter.emitidas);
      expect(repository.calls.last.page, 1);
      expect(provider.items, hasLength(20));
    });

    test('setFilter con el mismo filtro no vuelve a pedir', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);
      await provider.load();

      await provider.setFilter(InvoiceFilter.todas);

      expect(repository.calls, hasLength(1));
    });

    test('setSearch recorta el texto y reinicia la lista', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);
      await provider.load();

      await provider.setSearch('  proveedor ');

      expect(provider.search, 'proveedor');
      expect(repository.calls.last.search, 'proveedor');
      expect(repository.calls.last.page, 1);
    });

    test('un error en load deja el estado en error con el mensaje', () async {
      final repository = FakeInvoiceRepository()..fail = true;
      final provider = InvoicesProvider(repository);

      await provider.load();

      expect(provider.state, InvoicesState.error);
      expect(provider.errorMessage, 'Sin conexión');
    });

    test('un error al cargar más no borra la lista visible', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);
      await provider.load();

      repository.fail = true;
      await provider.loadNextPage();

      expect(provider.state, InvoicesState.loaded);
      expect(provider.items, hasLength(20));
      expect(provider.isLoadingMore, isFalse);
    });

    test('refresh que falla conserva la lista', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);
      await provider.load();

      repository.fail = true;
      await provider.refresh();

      expect(provider.state, InvoicesState.loaded);
      expect(provider.items, hasLength(20));
    });

    test('descarta la respuesta vieja si llega después de la nueva', () async {
      final repository = FakeInvoiceRepository();
      final provider = InvoicesProvider(repository);

      // La primera petición ("pro") se queda esperando.
      final slow = Completer<void>();
      repository.beforeAnswer = () => slow.future;
      final first = provider.setSearch('pro');

      // La segunda ("prov") responde enseguida.
      repository.beforeAnswer = null;
      await provider.setSearch('prov');
      final itemsAfterSecond = provider.items.map((i) => i.id).toList();

      // Ahora responde la vieja: no debe pisar el resultado.
      slow.complete();
      await first;

      expect(provider.items.map((i) => i.id).toList(), itemsAfterSecond);
      expect(provider.items.first.id, contains('prov'));
    });

    test('clear vacía la lista y quita filtro y búsqueda', () async {
      final provider = InvoicesProvider(FakeInvoiceRepository());
      await provider.setFilter(InvoiceFilter.emitidas);
      await provider.setSearch('acme');

      provider.clear();

      expect(provider.state, InvoicesState.loading);
      expect(provider.items, isEmpty);
      expect(provider.total, 0);
      expect(provider.filter, InvoiceFilter.todas);
      expect(provider.search, '');
      expect(provider.errorMessage, isNull);
    });

    test('una respuesta que llega después de clear se descarta', () async {
      final repository = FakeInvoiceRepository();
      final gate = Completer<void>();
      repository.beforeAnswer = () => gate.future;
      final provider = InvoicesProvider(repository);
      final slowLoad = provider.load();

      provider.clear();
      gate.complete();
      await slowLoad;

      expect(provider.items, isEmpty);
      expect(provider.state, InvoicesState.loading);
    });
  });
}
