import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/screens/invoice_detail_screen.dart';
import 'package:portal_cliente/screens/invoice_image_screen.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';
import 'package:portal_cliente/services/document_opener.dart';
import 'package:portal_cliente/utils/formatters.dart';
import 'package:provider/provider.dart';

InvoiceSummary _invoice({
  InvoiceType type = InvoiceType.recibida,
  InvoiceStatus status = InvoiceStatus.revisado,
  double base = 100,
  double vat = 21,
  double irpf = 0,
  double total = 121,
  String currency = 'EUR',
  bool hasPdf = true,
}) => InvoiceSummary(
  id: 'a1',
  type: type,
  issueDate: '2026-01-15',
  number: 'F-001',
  counterparty: const Counterparty(name: 'Papelería Sol', nif: 'B12345678'),
  base: base,
  vat: vat,
  irpf: irpf,
  total: total,
  currency: currency,
  status: status,
  hasPdf: hasPdf,
);

InvoiceDetail _reviewed(InvoiceSummary summary) => InvoiceDetail(
  summary: summary,
  reviewedBy: 'gestor@example.com',
  reviewedAt: '2026-01-20T12:00:00+01:00',
);

ApiException _apiError(ApiErrorCode code, String message) =>
    ApiException(message, ApiError(code: code, message: message));

InvoiceFile _file(String mimeType) => InvoiceFile(
  fileName: 'documento',
  mimeType: mimeType,
  bytes: Uint8List.fromList([1, 2, 3]),
);

/// Repositorio falso: `getInvoice` responde lo que diga [answer], y
/// `getInvoiceFile`, lo que diga [fileAnswer].
class _FakeRepository extends Fake implements InvoiceRepository {
  _FakeRepository(this.answer);

  Future<InvoiceDetail> Function() answer;
  final List<String> requestedIds = [];

  @override
  Future<InvoiceDetail> getInvoice(String invoiceId) {
    requestedIds.add(invoiceId);
    return answer();
  }

  Future<InvoiceFile> Function() fileAnswer = () async =>
      _file('application/pdf');
  int downloads = 0;

  @override
  Future<InvoiceFile> getInvoiceFile(String invoiceId) {
    downloads++;
    return fileAnswer();
  }
}

/// No toca el disco ni abre nada: apunta qué se ha pedido abrir.
class _FakeOpener extends Fake implements DocumentOpener {
  OpenDocumentResult result = OpenDocumentResult.opened;
  final List<String> openedTypes = [];

  @override
  Future<OpenDocumentResult> open({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    openedTypes.add(mimeType);
    return result;
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeRepository repository,
  InvoiceSummary invoice, {
  DocumentOpener? opener,
}) {
  return tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<InvoiceRepository>.value(value: repository),
        Provider<DocumentOpener>.value(value: opener ?? _FakeOpener()),
      ],
      child: MaterialApp(home: InvoiceDetailScreen(invoice: invoice)),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  testWidgets('pinta el resumen al instante y luego añade la revisión', (
    tester,
  ) async {
    final invoice = _invoice();
    final pending = Completer<InvoiceDetail>();
    final repository = _FakeRepository(() => pending.future);
    await _pump(tester, repository, invoice);

    expect(repository.requestedIds, ['a1']);
    expect(find.text('Papelería Sol'), findsOneWidget);
    expect(find.text('Proveedor'), findsOneWidget);
    expect(find.text(formatMoney(100)), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    pending.complete(_reviewed(invoice));
    await tester.pumpAndSettle();

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('gestor@example.com'), findsOneWidget);
    expect(find.text('20 ene 2026'), findsOneWidget);
  });

  testWidgets('si el detalle trae datos nuevos, sustituyen al resumen', (
    tester,
  ) async {
    final repository = _FakeRepository(
      () async => _reviewed(_invoice(base: 200, vat: 42, total: 242)),
    );
    await _pump(tester, repository, _invoice(status: InvoiceStatus.ok));
    await tester.pumpAndSettle();

    expect(find.text('Revisada'), findsOneWidget);
    expect(find.text('Por validar'), findsNothing);
    expect(find.text(formatMoney(200)), findsOneWidget);
  });

  testWidgets('emitida con IRPF: cliente y retención en negativo', (
    tester,
  ) async {
    final invoice = _invoice(
      type: InvoiceType.emitida,
      irpf: 15,
      total: 106,
      currency: 'USD',
    );
    await _pump(
      tester,
      _FakeRepository(() async => _reviewed(invoice)),
      invoice,
    );
    await tester.pumpAndSettle();

    expect(find.text('Cliente'), findsOneWidget);
    expect(find.text('Retención de IRPF'), findsOneWidget);
    expect(find.text(formatMoney(-15, currency: 'USD')), findsOneWidget);
  });

  testWidgets('ticket sin base: no inventa un 0,00 €', (tester) async {
    final invoice = _invoice(
      type: InvoiceType.ticket,
      base: 0,
      vat: 0,
      total: 12,
    );
    await _pump(
      tester,
      _FakeRepository(() async => _reviewed(invoice)),
      invoice,
    );
    await tester.pumpAndSettle();

    expect(find.text('No disponible'), findsNWidgets(2));
    expect(find.text(formatMoney(0)), findsNothing);
    expect(find.text('Retención de IRPF'), findsNothing);
  });

  testWidgets('sin conexión conserva los datos y permite reintentar', (
    tester,
  ) async {
    final invoice = _invoice();
    final repository = _FakeRepository(
      () async => throw _apiError(ApiErrorCode.networkError, 'Sin conexión'),
    );
    await _pump(tester, repository, invoice);
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Papelería Sol'), findsOneWidget);

    repository.answer = () async => _reviewed(invoice);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(repository.requestedIds, hasLength(2));
    expect(find.text('Sin conexión'), findsNothing);
    expect(find.text('gestor@example.com'), findsOneWidget);
  });

  testWidgets('un fallo al pedir el token también se muestra', (tester) async {
    await _pump(
      tester,
      _FakeRepository(
        () async => throw const AuthException('x', 'Fallo de sesión'),
      ),
      _invoice(),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fallo de sesión'), findsOneWidget);
  });

  testWidgets('NOT_FOUND: avisa y deja de mostrar los datos', (tester) async {
    await _pump(
      tester,
      _FakeRepository(
        () async => throw _apiError(ApiErrorCode.notFound, 'No existe'),
      ),
      _invoice(),
    );
    await tester.pumpAndSettle();

    expect(find.text('Factura no disponible'), findsOneWidget);
    expect(find.text('Papelería Sol'), findsNothing);
  });

  testWidgets('salir antes de la respuesta no da error', (tester) async {
    final pending = Completer<InvoiceDetail>();
    await _pump(tester, _FakeRepository(() => pending.future), _invoice());
    await tester.pumpWidget(const SizedBox());

    pending.complete(_reviewed(_invoice()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  group('Ver documento', () {
    late _FakeRepository repository;
    late _FakeOpener opener;

    setUp(() {
      repository = _FakeRepository(() async => _reviewed(_invoice()));
      opener = _FakeOpener();
    });

    Future<void> openScreen(WidgetTester tester) async {
      await _pump(tester, repository, _invoice(), opener: opener);
      await tester.pumpAndSettle();
    }

    Future<void> tapButton(WidgetTester tester) async {
      await tester.tap(find.text('Ver documento'));
      await tester.pumpAndSettle();
    }

    testWidgets('sin documento no hay botón', (tester) async {
      final invoice = _invoice(hasPdf: false);
      repository.answer = () async => _reviewed(invoice);
      await _pump(tester, repository, invoice);
      await tester.pumpAndSettle();

      expect(find.text('Ver documento'), findsNothing);
    });

    testWidgets('el PDF se abre fuera y solo se descarga una vez', (
      tester,
    ) async {
      await openScreen(tester);
      await tapButton(tester);
      await tapButton(tester);

      expect(opener.openedTypes, ['application/pdf', 'application/pdf']);
      expect(repository.downloads, 1);
    });

    testWidgets('la foto se abre dentro de la app', (tester) async {
      repository.fileAnswer = () async => _file('image/jpeg');
      await openScreen(tester);
      await tapButton(tester);

      expect(find.byType(InvoiceImageScreen), findsOneWidget);
      expect(opener.openedTypes, isEmpty);
    });

    testWidgets('mientras descarga, el botón no responde', (tester) async {
      final pending = Completer<InvoiceFile>();
      repository.fileAnswer = () => pending.future;
      await openScreen(tester);
      await tester.tap(find.text('Ver documento'));
      await tester.pump();
      await tester.tap(find.text('Descargando…'));
      await tester.pump();

      expect(repository.downloads, 1);

      pending.complete(_file('application/pdf'));
      await tester.pumpAndSettle();
      expect(find.text('Ver documento'), findsOneWidget);
    });

    testWidgets('si se sale durante la descarga, no abre nada', (tester) async {
      final pending = Completer<InvoiceFile>();
      repository.fileAnswer = () => pending.future;
      await openScreen(tester);
      await tester.tap(find.text('Ver documento'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());

      pending.complete(_file('application/pdf'));
      await tester.pumpAndSettle();

      expect(opener.openedTypes, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('avisa si falla la descarga y deja reintentar', (tester) async {
      repository.fileAnswer = () async =>
          throw _apiError(ApiErrorCode.networkError, 'Sin conexión');
      await openScreen(tester);
      await tapButton(tester);

      expect(find.text('Sin conexión'), findsOneWidget);

      repository.fileAnswer = () async => _file('application/pdf');
      await tapButton(tester);
      expect(opener.openedTypes, ['application/pdf']);
    });

    testWidgets('avisa si no hay app para abrir el PDF', (tester) async {
      opener.result = OpenDocumentResult.noApp;
      await openScreen(tester);
      await tapButton(tester);

      expect(
        find.text('No tienes ninguna app para abrir este documento'),
        findsOneWidget,
      );
    });
  });

  testWidgets('cabe en una pantalla estrecha con la letra al doble', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final invoice = _invoice(irpf: 15000, total: 1234567.89);
    await _pump(
      tester,
      _FakeRepository(() async => _reviewed(invoice)),
      invoice,
    );
    await tester.pumpAndSettle();

    // Un desbordamiento (franja amarilla y negra) haría fallar el test.
    expect(tester.takeException(), isNull);
  });
}
