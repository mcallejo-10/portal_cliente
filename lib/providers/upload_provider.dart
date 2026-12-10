import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';
import 'package:portal_cliente/utils/upload_validation.dart';

/// En qué punto está la subida, visto desde la app. No confundir con
/// [UploadState], que es el estado que devuelve el servidor.
enum UploadPhase { idle, uploading, processing, done, failed }

/// Sube una foto de factura y sigue su procesado hasta que termina.
class UploadProvider extends ChangeNotifier {
  UploadProvider(
    this._repository, {
    this.onFinished,
    this.pollInterval = const Duration(seconds: 3),
    this.maxPolls = 40,
  });

  final InvoiceRepository _repository;

  /// Se llama cuando el servidor termina (bien o mal), para recargar el
  /// listado. El provider no conoce el listado: solo avisa.
  final VoidCallback? onFinished;

  /// Cada cuánto se pregunta el estado. En los tests se pasa un valor corto.
  final Duration pollInterval;

  /// Cuántas veces se pregunta antes de dejar de esperar (40 × 3 s = 2 min).
  final int maxPolls;

  UploadPhase _phase = UploadPhase.idle;
  String? _message;
  Timer? _pollTimer;
  int _polls = 0;

  /// Evita lanzar una consulta nueva si la anterior aún no ha respondido.
  bool _checking = false;

  UploadPhase get phase => _phase;
  String? get message => _message;
  bool get isBusy =>
      _phase == UploadPhase.uploading || _phase == UploadPhase.processing;

  Future<void> upload({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (isBusy) return; // Una subida cada vez.

    _phase = UploadPhase.uploading;
    _message = 'Subiendo factura…';
    notifyListeners();

    try {
      // Pasar una foto a Base64 lleva su tiempo: en otro hilo, la pantalla
      // no se congela mientras tanto.
      final contentBase64 = await compute(base64Encode, bytes);
      final result = await _repository.uploadInvoice(
        fileName: fileName,
        // La validación ya ha comprobado el tipo antes de llegar aquí.
        mimeType: mimeTypeFor(fileName)!,
        contentBase64: contentBase64,
      );

      _phase = UploadPhase.processing;
      _message = 'Procesando factura…';
      notifyListeners();
      _startPolling(result.uploadId);
    } on ApiException catch (e) {
      _fail(_errorMessage(e));
    } on AuthException catch (e) {
      _fail(e.message);
    }
  }

  void _startPolling(String uploadId) {
    _polls = 0;
    _pollTimer = Timer.periodic(pollInterval, (_) => _checkStatus(uploadId));
  }

  Future<void> _checkStatus(String uploadId) async {
    if (_checking) return;
    _checking = true;

    try {
      _polls++;
      if (_polls > maxPolls) {
        // El servidor puede tardar hasta 5 minutos: no es un error, solo
        // dejamos de esperar. La factura aparecerá en el listado.
        _finish(
          UploadPhase.done,
          'Seguimos procesándola; la verás en Documentos en unos minutos',
        );
        return;
      }

      final status = await _repository.getUploadStatus(uploadId);
      switch (status.status) {
        case UploadState.procesado:
          _finish(UploadPhase.done, 'Factura procesada');
        case UploadState.revision:
          // Para el cliente es final: ahora le toca a la gestoría.
          _finish(
            UploadPhase.done,
            'Factura recibida. La gestoría la revisará',
          );
        case UploadState.duplicado:
          _finish(UploadPhase.failed, 'Esta factura ya estaba subida');
        case UploadState.error:
          _finish(UploadPhase.failed, 'No se ha podido procesar la factura');
        case UploadState.enCola ||
            UploadState.procesando ||
            UploadState.unknown:
          break; // Aún no ha terminado: el temporizador volverá a preguntar.
      }
    } on ApiException {
      // Un fallo suelto (p. ej. un corte de red) no corta la espera: se
      // reintenta en la siguiente vuelta. maxPolls evita esperar para siempre.
    } on AuthException {
      // Igual que arriba.
    } finally {
      _checking = false;
    }
  }

  /// El servidor ha terminado (o hemos dejado de esperar).
  void _finish(UploadPhase phase, String message) {
    _stopPolling();
    _phase = phase;
    _message = message;
    notifyListeners();
    // También si falla: las facturas con error salen en el listado.
    onFinished?.call();
  }

  /// La subida no ha llegado al servidor: no hay nada que recargar.
  void _fail(String message) {
    _phase = UploadPhase.failed;
    _message = message;
    notifyListeners();
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  String _errorMessage(ApiException e) {
    return switch (e.error.code) {
      ApiErrorCode.duplicate => 'Esta factura ya estaba subida',
      ApiErrorCode.fileTooLarge => 'La foto supera los 10 MB',
      ApiErrorCode.unsupportedMediaType =>
        'Solo se pueden subir fotos JPG o PNG',
      ApiErrorCode.clientFolderNotReady =>
        'Tu carpeta aún no está preparada. Contacta con la gestoría',
      ApiErrorCode.timeout || ApiErrorCode.networkError =>
        'No se ha podido subir. Comprueba la conexión',
      _ => e.message,
    };
  }

  /// Cierra el aviso de la pantalla. No hace nada si hay una subida en marcha.
  void reset() {
    if (isBusy) return;
    _phase = UploadPhase.idle;
    _message = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }
}
