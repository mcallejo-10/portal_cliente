import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_client.dart';
import 'package:portal_cliente/services/api_exception.dart';

class ApiInvoiceRepository extends InvoiceRepository {
  ApiInvoiceRepository(this._client);

  /// Para subir y descargar archivos: en Base64 pesan mucho y los 30 s de las
  /// demás llamadas se quedan cortos.
  static const _fileTimeout = Duration(seconds: 90);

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
  Future<InvoiceFile> getInvoiceFile(String invoiceId) async {
    final json = await _client.post(
      'getInvoiceFile',
      data: {'invoiceId': invoiceId},
      timeout: _fileTimeout,
      fromData: (d) => d as Map<String, dynamic>,
    );
    try {
      return InvoiceFile(
        fileName: json['fileName'] as String? ?? '',
        mimeType: json['mimeType'] as String? ?? '',
        // En otro hilo, como al subir: la pantalla no se congela.
        bytes: await compute(
          base64Decode,
          json['contentBase64'] as String? ?? '',
        ),
      );
    } on FormatException {
      const message = 'El documento ha llegado dañado';
      throw ApiException(
        message,
        const ApiError(code: ApiErrorCode.unknown, message: message),
      );
    }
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
      timeout: _fileTimeout,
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
