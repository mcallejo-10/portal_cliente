import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/utils/upload_validation.dart';

void main() {
  group('mimeTypeFor', () {
    test('jpg y jpeg son image/jpeg', () {
      expect(mimeTypeFor('foto.jpg'), 'image/jpeg');
      expect(mimeTypeFor('foto.jpeg'), 'image/jpeg');
    });

    test('png es image/png', () {
      expect(mimeTypeFor('foto.png'), 'image/png');
    });

    test('pdf es application/pdf', () {
      expect(mimeTypeFor('Factura.PDF'), 'application/pdf');
    });

    test('no distingue mayúsculas', () {
      expect(mimeTypeFor('IMG_001.JPG'), 'image/jpeg');
    });

    test('usa la última extensión si hay varios puntos', () {
      expect(mimeTypeFor('factura.final.png'), 'image/png');
      expect(mimeTypeFor('foto.png.pdf'), 'application/pdf');
      expect(mimeTypeFor('factura.pdf.exe'), isNull);
    });

    test('null si no está admitida o no hay extensión', () {
      expect(mimeTypeFor('factura.docx'), isNull);
      expect(mimeTypeFor('sin_extension'), isNull);
      expect(mimeTypeFor('jpg'), isNull);
      expect(mimeTypeFor('raro.'), isNull);
    });
  });

  group('validateUpload', () {
    test('un JPG de 1 MB es válido', () {
      expect(validateUpload('foto.jpg', 1024 * 1024), isNull);
    });

    test('rechaza tipos no admitidos', () {
      expect(
        validateUpload('factura.docx', 1000),
        'Solo se pueden subir archivos PDF, JPG o PNG',
      );
    });

    test('rechaza un archivo vacío', () {
      expect(validateUpload('foto.jpg', 0), 'El archivo está vacío');
    });

    test('justo en el límite es válido', () {
      expect(validateUpload('foto.jpg', maxUploadBytes), isNull);
    });

    test('un byte por encima del límite se rechaza', () {
      expect(
        validateUpload('foto.jpg', maxUploadBytes + 1),
        'El archivo supera los 10 MB',
      );
    });

    test('el tipo se comprueba antes que el tamaño', () {
      expect(
        validateUpload('factura.docx', maxUploadBytes + 1),
        'Solo se pueden subir archivos PDF, JPG o PNG',
      );
    });
  });
}
