import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/upload_provider.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';

ApiException _apiError(ApiErrorCode code) =>
    ApiException('Error del servidor', ApiError(code: code, message: 'x'));

/// Repository falso para la subida. [statuses] es la lista de respuestas que
/// dará getUploadStatus, una por consulta (la última se repite). Si un
/// elemento es una excepción, se lanza en vez de responder.
class FakeUploadRepository implements InvoiceRepository {
  FakeUploadRepository({this.statuses = const [UploadState.procesado]});

  List<Object> statuses;
  ApiException? uploadError;

  /// Si se pone, uploadInvoice espera a que se complete (subida lenta).
  Completer<void>? uploadGate;

  /// El uploadId de cada consulta de estado, en orden.
  final List<String> statusIds = [];
  final List<({String fileName, String mimeType, String contentBase64})>
  uploads = [];
  int statusCalls = 0;

  @override
  Future<InvoiceDetail> getInvoice(String invoiceId) =>
      throw UnimplementedError();

  @override
  Future<InvoiceFile> getInvoiceFile(String invoiceId) =>
      throw UnimplementedError();

  @override
  Future<UploadResult> uploadInvoice({
    required String fileName,
    required String mimeType,
    required String contentBase64,
  }) async {
    uploads.add((
      fileName: fileName,
      mimeType: mimeType,
      contentBase64: contentBase64,
    ));
    await uploadGate?.future;
    if (uploadError != null) throw uploadError!;
    return UploadResult(uploadId: 'up-${uploads.length}', fileId: 'file-1');
  }

  @override
  Future<UploadStatusResult> getUploadStatus(String uploadId) async {
    final answer = statuses[statusCalls.clamp(0, statuses.length - 1)];
    statusCalls++;
    statusIds.add(uploadId);
    if (answer is Exception) throw answer;
    return UploadStatusResult(
      uploadId: uploadId,
      fileId: 'file-1',
      status: answer as UploadState,
      notes: '',
      updatedAt: '',
    );
  }

  @override
  Future<InvoicePage> getInvoices({
    InvoiceFilter tipo = InvoiceFilter.todas,
    String search = '',
    int page = 1,
    int pageSize = 20,
    String? dateFrom,
    String? dateTo,
  }) => throw UnimplementedError();
}

final _bytes = Uint8List.fromList(utf8.encode('foto de prueba'));

/// Espera (con tiempo real, pero corto) a que se cumpla [condition].
Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Espera a que el servidor dé un resultado final (bien o mal).
Future<void> _waitUntilFinished(UploadProvider provider) => _waitFor(
  () =>
      provider.phase == UploadPhase.done ||
      provider.phase == UploadPhase.failed,
);

void main() {
  late FakeUploadRepository repository;
  late int finishedCalls;
  late UploadProvider provider;

  UploadProvider build({int maxPolls = 40}) => UploadProvider(
    repository,
    onFinished: () => finishedCalls++,
    pollInterval: const Duration(milliseconds: 1),
    maxPolls: maxPolls,
  );

  setUp(() {
    repository = FakeUploadRepository();
    finishedCalls = 0;
    provider = build();
  });

  test('empieza sin subida y sin mensaje', () {
    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);
    expect(provider.isBusy, isFalse);
  });

  test('sube en Base64 con el tipo correcto y termina en procesado', () async {
    final phases = <UploadPhase>[];
    provider.addListener(() => phases.add(provider.phase));

    await provider.upload(fileName: 'factura.JPG', bytes: _bytes);
    expect(provider.phase, UploadPhase.pending);
    expect(provider.message, 'Factura enviada. Pendiente de procesar');
    // Ya está en INBOX: se puede subir otra.
    expect(provider.isBusy, isFalse);

    await _waitUntilFinished(provider);

    expect(phases, [
      UploadPhase.uploading,
      UploadPhase.pending,
      UploadPhase.done,
    ]);
    expect(provider.message, 'Factura procesada');
    expect(repository.uploads.single.mimeType, 'image/jpeg');
    expect(repository.uploads.single.contentBase64, base64Encode(_bytes));
    expect(finishedCalls, 1);
  });

  test('el mensaje sigue el estado del servidor y para en revisión', () async {
    repository.statuses = [
      UploadState.enCola,
      UploadState.enCola,
      UploadState.procesando,
      UploadState.revision,
    ];
    final messages = <String?>[];
    provider.addListener(() => messages.add(provider.message));

    await provider.upload(fileName: 'factura.png', bytes: _bytes);
    await _waitUntilFinished(provider);

    expect(provider.phase, UploadPhase.done);
    // Sin repetidos: los dos "en cola" no redibujan dos veces.
    expect(messages, [
      'Subiendo factura…',
      'Factura enviada. Pendiente de procesar',
      'Leyendo los datos de la factura…',
      'Factura procesada. Pendiente de revisión por la gestoría',
    ]);
    expect(repository.statusCalls, 4);

    // El temporizador está parado: no hay más consultas.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repository.statusCalls, 4);
  });

  test('duplicado en el procesado: falla pero recarga el listado', () async {
    repository.statuses = [UploadState.duplicado];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitUntilFinished(provider);

    expect(provider.phase, UploadPhase.failed);
    expect(provider.message, 'Esta factura ya estaba subida');
    expect(finishedCalls, 1);
  });

  test('un fallo de red al consultar se reintenta', () async {
    repository.statuses = [
      _apiError(ApiErrorCode.networkError),
      UploadState.procesado,
    ];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitUntilFinished(provider);

    expect(provider.phase, UploadPhase.done);
    expect(repository.statusCalls, 2);
  });

  test('deja de esperar al llegar a maxPolls', () async {
    repository.statuses = [UploadState.procesando];
    provider = build(maxPolls: 3);

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => finishedCalls > 0);

    // Sigue pendiente (no es un error), pero ya no se pregunta más.
    expect(provider.phase, UploadPhase.pending);
    expect(provider.message, startsWith('Pendiente de procesar. La verás'));
    expect(repository.statusCalls, 3);
    expect(finishedCalls, 1);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repository.statusCalls, 3);
  });

  group('errores al subir', () {
    final cases = {
      ApiErrorCode.duplicate: 'Esta factura ya estaba subida',
      ApiErrorCode.fileTooLarge: 'El archivo supera los 10 MB',
      ApiErrorCode.unsupportedMediaType:
          'Solo se pueden subir archivos PDF, JPG o PNG',
      ApiErrorCode.clientFolderNotReady:
          'Tu carpeta aún no está preparada. Contacta con la gestoría',
      ApiErrorCode.timeout: 'No se ha podido subir. Comprueba la conexión',
      ApiErrorCode.internalError: 'Error del servidor',
    };

    for (final MapEntry(key: code, value: message) in cases.entries) {
      test('${code.name} → "$message"', () async {
        repository.uploadError = _apiError(code);

        await provider.upload(fileName: 'factura.jpg', bytes: _bytes);

        expect(provider.phase, UploadPhase.failed);
        expect(provider.message, message);
        expect(repository.statusCalls, 0);
        // No ha llegado nada al servidor: no hay que recargar.
        expect(finishedCalls, 0);
      });
    }
  });

  test('ignora una segunda subida mientras se envía la primera', () async {
    repository.uploadGate = Completer<void>();

    final first = provider.upload(fileName: 'a.jpg', bytes: _bytes);
    await _waitFor(() => repository.uploads.isNotEmpty);
    expect(provider.isBusy, isTrue);
    await provider.upload(fileName: 'b.jpg', bytes: _bytes);

    repository.uploadGate!.complete();
    await first;
    expect(repository.uploads.map((u) => u.fileName), ['a.jpg']);
    provider.dispose();
  });

  test('una subida nueva sustituye a la pendiente', () async {
    repository.statuses = [UploadState.enCola];

    await provider.upload(fileName: 'a.jpg', bytes: _bytes);
    await _waitFor(() => repository.statusIds.isNotEmpty);
    await provider.upload(fileName: 'b.jpg', bytes: _bytes);
    final callsAtSecond = repository.statusIds.length;
    await _waitFor(() => repository.statusIds.length > callsAtSecond + 2);

    expect(repository.uploads.map((u) => u.fileName), ['a.jpg', 'b.jpg']);
    // Desde la segunda subida solo se pregunta por la nueva.
    expect(repository.statusIds.skip(callsAtSecond), everyElement('up-2'));
    provider.dispose();
  });

  test('reset no hace nada mientras se envía la foto', () async {
    repository.uploadGate = Completer<void>();

    final pending = provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => repository.uploads.isNotEmpty);
    provider.reset();
    expect(provider.phase, UploadPhase.uploading);

    repository.uploadGate!.complete();
    await pending;
    provider.dispose();
  });

  test('reset durante la espera cierra el aviso y deja de preguntar', () async {
    repository.statuses = [UploadState.enCola];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => repository.statusCalls > 0);
    provider.reset();
    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);

    final callsAtReset = repository.statusCalls;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // Como mucho, la consulta que ya estaba en marcha.
    expect(repository.statusCalls, lessThanOrEqualTo(callsAtReset + 1));
    expect(provider.phase, UploadPhase.idle);
  });

  test('reset limpia el aviso cuando ha terminado', () async {
    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitUntilFinished(provider);

    provider.reset();
    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);
  });

  test('dispose para el temporizador', () async {
    repository.statuses = [UploadState.procesando];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    provider.dispose();
    final callsAtDispose = repository.statusCalls;

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repository.statusCalls, callsAtDispose);
  });

  test('clear deja de seguir una subida pendiente y vuelve a idle', () async {
    repository.statuses = [UploadState.enCola];
    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => repository.statusCalls > 0);

    provider.clear();
    final callsAtClear = repository.statusCalls;
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);
    // Como mucho, la consulta que ya estaba en marcha: ninguna nueva.
    expect(repository.statusCalls, lessThanOrEqualTo(callsAtClear + 1));
  });

  test('una subida que termina después de clear se abandona', () async {
    // Se cierra sesión mientras la foto se está enviando...
    final gate = Completer<void>();
    repository.uploadGate = gate;
    final slowUpload = provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => repository.uploads.isNotEmpty);

    provider.clear();
    gate.complete();
    await slowUpload;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // ...y el siguiente cliente no ve su aviso ni se pregunta por ella.
    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);
    expect(repository.statusCalls, 0);
    // Y se puede subir otra sin quedarse bloqueado.
    expect(provider.isBusy, isFalse);
  });

  test('un error que llega después de clear no muestra aviso', () async {
    final gate = Completer<void>();
    repository.uploadGate = gate;
    repository.uploadError = _apiError(ApiErrorCode.networkError);
    final slowUpload = provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitFor(() => repository.uploads.isNotEmpty);

    provider.clear();
    gate.complete();
    await slowUpload;

    expect(provider.phase, UploadPhase.idle);
    expect(provider.message, isNull);
  });
}
