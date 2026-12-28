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
///
/// - [uploading]: la app está enviando el archivo (segundos). Bloquea el botón +.
/// - [pending]: el archivo ya está en INBOX y esperamos a FacturIA (de minutos a
///   horas). La app no trabaja: no bloquea nada.
enum UploadPhase { idle, uploading, pending, done, failed }

/// Sube una factura (foto o PDF) y sigue su procesado hasta que termina.
///
/// Sigue una sola subida: si se sube otra mientras la anterior está pendiente,
/// se deja de seguir la anterior (no se pierde: ya está en INBOX y saldrá en
/// Documentos).
/// Para la versión con varias subidas a la vez, ver §9 del plan.
class UploadProvider extends ChangeNotifier {
  UploadProvider(
    this._repository, {
    this.onFinished,
    this.pollInterval = const Duration(seconds: 10),
    this.maxPolls = 30,
  });

  final InvoiceRepository _repository;

  /// Se llama cuando el servidor termina (bien o mal), para recargar el
  /// listado. El provider no conoce el listado: solo avisa.
  final VoidCallback? onFinished;

  /// Cada cuánto se pregunta el estado. En los tests se pasa un valor corto.
  final Duration pollInterval;

  /// Cuántas veces se pregunta antes de dejar de esperar (30 × 10 s = 5 min).
  /// Mientras el procesado en FacturIA sea manual, casi siempre se llegará al
  /// límite; cuando sea automático, se puede volver a 3 s.
  final int maxPolls;

  UploadPhase _phase = UploadPhase.idle;
  String? _message;
  Timer? _pollTimer;
  int _polls = 0;

  /// La subida que se está siguiendo. Sirve para descartar la respuesta de
  /// una consulta antigua que llega después de cambiar de subida o de cerrar.
  String? _uploadId;

  /// Evita lanzar una consulta nueva si la anterior aún no ha respondido.
  bool _checking = false;

  /// Número de la subida en curso. clear() lo sube: si al volver de un
  /// `await` ya no coincide, la sesión se cerró mientras tanto y la subida
  /// se abandona sin tocar nada.
  int _attempt = 0;

  UploadPhase get phase => _phase;
  String? get message => _message;

  /// Solo mientras se envía el archivo: esperar a FacturIA no bloquea.
  bool get isBusy => _phase == UploadPhase.uploading;

  Future<void> upload({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (isBusy) return; // No se envían dos archivos a la vez.
    final attempt = ++_attempt;

    // Si la anterior estaba pendiente, se deja de seguir (ya está en INBOX).
    _stopPolling();

    _phase = UploadPhase.uploading;
    _message = 'Subiendo factura…';
    notifyListeners();

    try {
      // Pasar un archivo a Base64 lleva su tiempo: en otro hilo, la pantalla
      // no se congela mientras tanto.
      final contentBase64 = await compute(base64Encode, bytes);
      // Si se cerró sesión mientras se preparaba el archivo, no se envía: el
      // token ya sería el del cliente siguiente.
      if (attempt != _attempt) return;
      final result = await _repository.uploadInvoice(
        fileName: fileName,
        // La validación ya ha comprobado el tipo antes de llegar aquí.
        mimeType: mimeTypeFor(fileName)!,
        contentBase64: contentBase64,
      );
      if (attempt != _attempt) return;

      _phase = UploadPhase.pending;
      _message = _pendingToProcess;
      notifyListeners();
      _startPolling(result.uploadId);
    } on ApiException catch (e) {
      if (attempt != _attempt) return;
      _fail(_errorMessage(e));
    } on AuthException catch (e) {
      if (attempt != _attempt) return;
      _fail(e.message);
    }
  }

  static const _pendingToProcess = 'Factura enviada. Pendiente de procesar';

  void _startPolling(String uploadId) {
    _uploadId = uploadId;
    _polls = 0;
    _pollTimer = Timer.periodic(pollInterval, (_) => _checkStatus(uploadId));
  }

  Future<void> _checkStatus(String uploadId) async {
    if (_checking) return;
    _checking = true;

    try {
      _polls++;
      if (_polls > maxPolls) {
        // No es un error: solo dejamos de preguntar. Sigue en "pendiente"
        // y la factura aparecerá en el listado cuando FacturIA la lea.
        _finish(
          UploadPhase.pending,
          'Pendiente de procesar. La verás en Documentos cuando esté lista',
        );
        return;
      }

      final status = await _repository.getUploadStatus(uploadId);
      // Mientras esperábamos se ha subido otra o se ha cerrado el aviso.
      if (uploadId != _uploadId) return;

      switch (status.status) {
        case UploadState.enCola:
          _setMessage(_pendingToProcess);
        case UploadState.procesando:
          _setMessage('Leyendo los datos de la factura…');
        case UploadState.procesado:
          _finish(UploadPhase.done, 'Factura procesada');
        case UploadState.revision:
          // Para el cliente es final: ahora le toca a la gestoría.
          _finish(
            UploadPhase.done,
            'Factura procesada. Pendiente de revisión por la gestoría',
          );
        case UploadState.duplicado:
          _finish(UploadPhase.failed, 'Esta factura ya estaba subida');
        case UploadState.error:
          _finish(UploadPhase.failed, 'No se ha podido procesar la factura');
        case UploadState.unknown:
          break; // Estado nuevo que la app no conoce: se vuelve a preguntar.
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

  /// Cambia el texto sin cambiar de fase. Solo avisa si cambia de verdad,
  /// para no redibujar la pantalla cada 10 s con lo mismo.
  void _setMessage(String message) {
    if (message == _message) return;
    _message = message;
    notifyListeners();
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
    _uploadId = null;
  }

  String _errorMessage(ApiException e) {
    return switch (e.error.code) {
      ApiErrorCode.duplicate => 'Esta factura ya estaba subida',
      ApiErrorCode.fileTooLarge => 'El archivo supera los 10 MB',
      ApiErrorCode.unsupportedMediaType =>
        'Solo se pueden subir archivos PDF, JPG o PNG',
      ApiErrorCode.clientFolderNotReady =>
        'Tu carpeta aún no está preparada. Contacta con la gestoría',
      ApiErrorCode.timeout || ApiErrorCode.networkError =>
        'No se ha podido subir. Comprueba la conexión',
      _ => e.message,
    };
  }

  /// Cierra el aviso de la pantalla. Mientras se envía el archivo no hace nada;
  /// si está pendiente, deja de seguirla (la factura ya está en INBOX).
  void reset() {
    if (isBusy) return;
    _stopPolling();
    _phase = UploadPhase.idle;
    _message = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }

  /// Al cerrar sesión: deja de seguir la subida, abandona la que se esté
  /// enviando (ver [_attempt]) y quita el aviso.
  void clear() {
    _attempt++;
    _stopPolling();
    _phase = UploadPhase.idle;
    _message = null;
    notifyListeners();
  }
}
