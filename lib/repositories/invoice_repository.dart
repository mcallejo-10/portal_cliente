import 'package:portal_cliente/models/invoice_model.dart';

abstract class InvoiceRepository {
  Future<InvoicePage> getInvoices({
    InvoiceFilter tipo = InvoiceFilter.todas,
    String search = '',
    int page = 1,
    int pageSize = 20,
    String? dateFrom,
    String? dateTo,
  });

  /// Detalle de una factura. Lanza `NOT_FOUND` si no existe o es de otro
  /// cliente.
  Future<InvoiceDetail> getInvoice(String invoiceId);

  /// Documento original de una factura, listo para mostrar. Es una llamada
  /// lenta: el archivo entero viaja dentro de la respuesta.
  Future<InvoiceFile> getInvoiceFile(String invoiceId);

  /// Sube un archivo ya codificado en Base64 (la codificación se hace fuera del
  /// hilo principal, en quien llama). Puede lanzar `DUPLICATE`, `FILE_TOO_LARGE`,
  /// `UNSUPPORTED_MEDIA_TYPE` o `CLIENT_FOLDER_NOT_READY`.
  Future<UploadResult> uploadInvoice({
    required String fileName,
    required String mimeType,
    required String contentBase64,
  });

  /// Estado del procesamiento de una subida (para el sondeo).
  Future<UploadStatusResult> getUploadStatus(String uploadId);
}
