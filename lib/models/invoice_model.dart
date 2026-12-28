import 'dart:typed_data';

import 'api_response.dart';

enum InvoiceType { emitida, recibida, ticket, unknown }

enum InvoiceStatus { revisado, revisionNeeded, noFactura, ok, unknown }

/// Filtro de tipo del listado (`tipo` en `getInvoices`). A diferencia de
/// [InvoiceType], incluye "todas".
enum InvoiceFilter {
  todas,
  emitidas,
  recibidas,
  tickets;

  /// Valor que espera la API: `TODAS`, `EMITIDAS`, `RECIBIDAS`, `TICKETS`.
  String get apiValue => name.toUpperCase();
}

class Counterparty {
  const Counterparty({required this.name, required this.nif});

  final String name;
  final String nif;

  factory Counterparty.fromJson(Map<String, dynamic> json) {
    return Counterparty(
      name: json['name'] as String? ?? '',
      nif: json['nif'] as String? ?? '',
    );
  }
}

class InvoiceSummary {
  const InvoiceSummary({
    required this.id,
    required this.type,
    required this.issueDate,
    required this.number,
    required this.counterparty,
    required this.base,
    required this.vat,
    required this.irpf,
    required this.total,
    required this.currency,
    required this.status,
    required this.hasPdf,
  });

  final String id;
  final InvoiceType type;
  final String issueDate;
  final String number;
  final Counterparty counterparty;
  final double base;
  final double vat;
  final double irpf;
  final double total;
  final String currency;
  final InvoiceStatus status;
  final bool hasPdf;

  factory InvoiceSummary.fromJson(Map<String, dynamic> json) {
    return InvoiceSummary(
      id: json['id'] as String? ?? '',
      type: enumFromApi(InvoiceType.values, json['type'], InvoiceType.unknown),
      issueDate: json['issueDate'] as String? ?? '',
      number: json['number'] as String? ?? '',
      counterparty: Counterparty.fromJson(
        json['counterparty'] as Map<String, dynamic>? ?? const {},
      ),
      base: (json['base'] as num?)?.toDouble() ?? 0,
      vat: (json['vat'] as num?)?.toDouble() ?? 0,
      irpf: (json['irpf'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      currency: json['currency'] as String? ?? 'EUR',
      status: enumFromApi(
        InvoiceStatus.values,
        json['status'],
        InvoiceStatus.unknown,
      ),
      hasPdf: json['hasPdf'] as bool? ?? false,
    );
  }
}

/// Detalle de una factura (`getInvoice`): el resumen del listado más los datos
/// de la revisión, que llegan vacíos si todavía no se ha revisado.
class InvoiceDetail {
  const InvoiceDetail({
    required this.summary,
    required this.reviewedBy,
    required this.reviewedAt,
  });

  final InvoiceSummary summary;
  final String reviewedBy;
  final String reviewedAt;

  /// La API manda todos los campos en el mismo nivel, así que el resumen se
  /// lee del mismo JSON.
  factory InvoiceDetail.fromJson(Map<String, dynamic> json) {
    return InvoiceDetail(
      summary: InvoiceSummary.fromJson(json),
      reviewedBy: json['reviewedBy'] as String? ?? '',
      reviewedAt: json['reviewedAt'] as String? ?? '',
    );
  }
}

/// Documento original de una factura (`getInvoiceFile`): un PDF o una foto,
/// ya decodificado del Base64 en el que viaja.
class InvoiceFile {
  const InvoiceFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;

  /// Los formatos que Flutter sabe pintar sin ayuda de otra app.
  bool get isImage => mimeType == 'image/jpeg' || mimeType == 'image/png';
}

class InvoicePage {
  const InvoicePage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<InvoiceSummary> items;
  final int page;
  final int pageSize;
  final int total;

  factory InvoicePage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return InvoicePage(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(InvoiceSummary.fromJson)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }
}

enum UploadState {
  enCola,
  procesando,
  revision,
  procesado,
  error,
  duplicado,
  unknown,
}

class UploadResult {
  const UploadResult({required this.uploadId, required this.fileId});

  final String uploadId;
  final String fileId;

  factory UploadResult.fromJson(Map<String, dynamic> json) {
    return UploadResult(
      uploadId: json['uploadId'] as String? ?? '',
      fileId: json['fileId'] as String? ?? '',
    );
  }
}

class UploadStatusResult {
  const UploadStatusResult({
    required this.uploadId,
    required this.fileId,
    required this.status,
    required this.notes,
    required this.updatedAt,
  });

  final String uploadId;
  final String fileId;
  final UploadState status;
  final String notes;
  final String updatedAt;

  factory UploadStatusResult.fromJson(Map<String, dynamic> json) {
    return UploadStatusResult(
      uploadId: json['uploadId'] as String? ?? '',
      fileId: json['fileId'] as String? ?? '',
      status: enumFromApi(
        UploadState.values,
        json['status'],
        UploadState.unknown,
      ),
      notes: json['notes'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}
