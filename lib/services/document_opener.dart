import 'dart:io';

import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

enum OpenDocumentResult { opened, noApp, failed }

/// Abre un documento con la app que tenga el móvil para ese tipo (p. ej. el
/// visor de PDF).
///
/// Otra app solo puede leer un archivo, no unos bytes en memoria: hay que
/// guardarlo antes. Va a la caché privada de la app y como mucho hay uno: se
/// borra al abrir otro y al cerrar sesión ([clear]).
class DocumentOpener {
  /// Los parámetros solo se pasan en los tests.
  DocumentOpener({
    this._getTempDirectory = getTemporaryDirectory,
    this._openFile = _openWithSystem,
  });

  final Future<Directory> Function() _getTempDirectory;
  final Future<OpenResult> Function(String path, String mimeType) _openFile;

  static Future<OpenResult> _openWithSystem(String path, String mimeType) =>
      OpenFilex.open(path, type: mimeType);

  Future<Directory> _directory() async =>
      Directory('${(await _getTempDirectory()).path}/invoice_documents');

  Future<OpenDocumentResult> open({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    try {
      await clear();
      final directory = await (await _directory()).create(recursive: true);
      final file = File('${directory.path}/${_safeName(fileName, mimeType)}');
      await file.writeAsBytes(bytes, flush: true);

      final result = await _openFile(file.path, mimeType);
      return switch (result.type) {
        ResultType.done => OpenDocumentResult.opened,
        ResultType.noAppToOpen => OpenDocumentResult.noApp,
        _ => OpenDocumentResult.failed,
      };
    } on FileSystemException {
      return OpenDocumentResult.failed; // Por ejemplo, sin espacio.
    } on PlatformException {
      return OpenDocumentResult.failed;
    } on MissingPluginException {
      // La app instalada se compiló antes de añadir el plugin. No es una
      // PlatformException: sin esto, el botón fallaría sin decir nada.
      return OpenDocumentResult.failed;
    }
  }

  /// Borra el documento guardado, si lo hay.
  Future<void> clear() async {
    try {
      final directory = await _directory();
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException {
      // Si no se puede borrar ahora, se intentará la próxima vez.
    }
  }

  /// El nombre viene del servidor: sin barras no puede salirse de la carpeta.
  /// iOS elige el visor por la extensión, así que un PDF siempre la lleva.
  static String _safeName(String fileName, String mimeType) {
    final name = fileName.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
    final isPdf = mimeType == 'application/pdf';
    if (isPdf && !name.toLowerCase().endsWith('.pdf')) return '$name.pdf';
    return name.isEmpty ? 'documento' : name;
  }
}
