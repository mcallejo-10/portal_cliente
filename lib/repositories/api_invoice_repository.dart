import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_client.dart';

class ApiInvoiceRepository extends InvoiceRepository {
  ApiInvoiceRepository(this._client);

  static const _uploadTimeout = Duration(seconds: 90);

  final ApiClient _client;

  @override
  Future<InvoicePage> getInvoices({
    InvoiceFilter tipo = InvoiceFilter.todas,
    String search = '',
    int page = 1,
    int pageSize = 20,
    String? dateFrom,
    String? dateTo,
  }) {
    return _client.post(
      'getInvoices',
      data: {
        'tipo': tipo.apiValue,
        if (search.isNotEmpty) 'search': search,
        'page': page,
        'pageSize': pageSize,
        'dateFrom': ?dateFrom,
        'dateTo': ?dateTo,
      },
      fromData: (d) => InvoicePage.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<InvoiceDetail> getInvoice(String invoiceId) {
    return _client.post(
      'getInvoice',
      data: {'invoiceId': invoiceId},
      fromData: (d) => InvoiceDetail.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<UploadResult> uploadInvoice({
    required String fileName,
    required String mimeType,
    required String contentBase64,
  }) {
    return _client.post(
      'uploadInvoice',
      data: {
        'fileName': fileName,
        'mimeType': mimeType,
        'contentBase64': contentBase64,
      },
      // El Base64 de una foto pesa mucho: el límite de 30 s se queda corto.
      timeout: _uploadTimeout,
      fromData: (d) => UploadResult.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<UploadStatusResult> getUploadStatus(String uploadId) {
    return _client.post(
      'getUploadStatus',
      data: {'uploadId': uploadId},
      fromData: (d) => UploadStatusResult.fromJson(d as Map<String, dynamic>),
    );
  }
}
