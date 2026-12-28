/// Tamaño máximo de una subida, en bytes (10 MB, como `PORTAL_MAX_UPLOAD_MB`
/// en la API).
const int maxUploadBytes = 10 * 1024 * 1024;

/// Extensiones admitidas y su tipo MIME: los tres formatos que acepta la API.
const Map<String, String> _mimeTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'pdf': 'application/pdf',
};

/// Tipo MIME según la extensión del nombre ("IMG_001.JPG" → "image/jpeg"),
/// o `null` si no tiene extensión o no está admitida.
String? mimeTypeFor(String filename) {
  final dot = filename.lastIndexOf('.');
  if (dot == -1) return null;
  final extension = filename.substring(dot + 1).toLowerCase();
  return _mimeTypes[extension];
}

/// Mensaje de error para el usuario, o `null` si el archivo se puede subir.
String? validateUpload(String filename, int fileSizeInBytes) {
  if (mimeTypeFor(filename) == null) {
    return 'Solo se pueden subir archivos PDF, JPG o PNG';
  }
  if (fileSizeInBytes == 0) return 'El archivo está vacío';
  if (fileSizeInBytes > maxUploadBytes) {
    return 'El archivo supera los ${maxUploadBytes ~/ (1024 * 1024)} MB';
  }
  return null;
}
