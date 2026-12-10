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
  final List<({String fileName, String mimeType, String contentBase64})>
  uploads = [];
  int statusCalls = 0;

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
    if (uploadError != null) throw uploadError!;
    return const UploadResult(uploadId: 'up-1', fileId: 'file-1');
  }

  @override
  Future<UploadStatusResult> getUploadStatus(String uploadId) async {
    final answer = statuses[statusCalls.clamp(0, statuses.length - 1)];
    statusCalls++;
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

/// Espera (con tiempo real, pero corto) a que termine la subida.
Future<void> _waitUntilDone(UploadProvider provider) async {
  for (var i = 0; i < 200 && provider.isBusy; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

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
    expect(provider.phase, UploadPhase.processing);

    await _waitUntilDone(provider);

    expect(phases, [
      UploadPhase.uploading,
      UploadPhase.processing,
      UploadPhase.done,
    ]);
    expect(provider.message, 'Factura procesada');
    expect(repository.uploads.single.mimeType, 'image/jpeg');
    expect(repository.uploads.single.contentBase64, base64Encode(_bytes));
    expect(finishedCalls, 1);
  });

  test('sigue preguntando mientras está en cola y para en revisión', () async {
    repository.statuses = [
      UploadState.enCola,
      UploadState.procesando,
      UploadState.revision,
    ];

    await provider.upload(fileName: 'factura.png', bytes: _bytes);
    await _waitUntilDone(provider);

    expect(provider.phase, UploadPhase.done);
    expect(provider.message, 'Factura recibida. La gestoría la revisará');
    expect(repository.statusCalls, 3);

    // El temporizador está parado: no hay más consultas.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repository.statusCalls, 3);
  });

  test('duplicado en el procesado: falla pero recarga el listado', () async {
    repository.statuses = [UploadState.duplicado];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitUntilDone(provider);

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
    await _waitUntilDone(provider);

    expect(provider.phase, UploadPhase.done);
    expect(repository.statusCalls, 2);
  });

  test('deja de esperar al llegar a maxPolls', () async {
    repository.statuses = [UploadState.procesando];
    provider = build(maxPolls: 3);

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    await _waitUntilDone(provider);

    expect(provider.phase, UploadPhase.done);
    expect(provider.message, startsWith('Seguimos procesándola'));
    expect(repository.statusCalls, 3);
    expect(finishedCalls, 1);
  });

  group('errores al subir', () {
    final cases = {
      ApiErrorCode.duplicate: 'Esta factura ya estaba subida',
      ApiErrorCode.fileTooLarge: 'La foto supera los 10 MB',
      ApiErrorCode.unsupportedMediaType: 'Solo se pueden subir fotos JPG o PNG',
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

  test('ignora una segunda subida mientras hay una en marcha', () async {
    repository.statuses = [UploadState.procesando];

    await provider.upload(fileName: 'a.jpg', bytes: _bytes);
    await provider.upload(fileName: 'b.jpg', bytes: _bytes);

    expect(repository.uploads.map((u) => u.fileName), ['a.jpg']);
    provider.dispose();
  });

  test('reset limpia el aviso, pero no durante una subida', () async {
    repository.statuses = [UploadState.procesando, UploadState.procesado];

    await provider.upload(fileName: 'factura.jpg', bytes: _bytes);
    provider.reset();
    expect(provider.phase, UploadPhase.processing);

    await _waitUntilDone(provider);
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
}
