import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/api_invoice_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';

import 'test_helpers.dart';

// JSON de ejemplo tomado de docs/API_CONTRACT.md (§5.1).
const _pageJson = {
  'items': [
    {
      'id': 'a1',
      'type': 'RECIBIDA',
      'issueDate': '2026-01-15',
      'number': 'F-2026-001',
      'counterparty': {'name': 'Proveedor SL', 'nif': 'B12345678'},
      'base': 100.0,
      'vat': 21.0,
      'irpf': 0.0,
      'total': 121.0,
      'currency': 'EUR',
      'status': 'REVISADO',
      'hasPdf': true,
    },
    {
      'id': 'a2',
      'type': 'EMITIDA',
      'issueDate': '2026-01-20',
      'number': 'F-2026-002',
      'counterparty': {'name': 'Cliente SA', 'nif': 'A87654321'},
      'base': 200.0,
      'vat': 42.0,
      'irpf': 0.0,
      'total': 242.0,
      'currency': 'EUR',
      'status': 'REVISION_NEEDED',
      'hasPdf': false,
    },
  ],
  'page': 1,
  'pageSize': 20,
  'total': 18,
};

void main() {
  group('ApiInvoiceRepository', () {
    test('getInvoices pide la acción y mapea la página', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({'ok': true, 'data': _pageJson});
        }, getToken: (refresh) async => 'token'),
      );

      final page = await repository.getInvoices();

      expect(sent['action'], 'getInvoices');
      expect(page.items, hasLength(2));
      expect(page.total, 18);
      expect(page.items[0].id, 'a1');
      expect(page.items[0].type, InvoiceType.recibida);
      expect(page.items[0].status, InvoiceStatus.revisado);
      expect(page.items[0].counterparty.nif, 'B12345678');
      expect(page.items[1].type, InvoiceType.emitida);
      expect(page.items[1].status, InvoiceStatus.revisionNeeded);
    });

    test('envía tipo, página y tamaño; omite search y fechas vacíos', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({'ok': true, 'data': _pageJson});
        }, getToken: (refresh) async => 'token'),
      );

      await repository.getInvoices(
        tipo: InvoiceFilter.recibidas,
        page: 2,
        pageSize: 10,
      );

      expect(sent['data'], {'tipo': 'RECIBIDAS', 'page': 2, 'pageSize': 10});
    });

    test('incluye search y fechas cuando se pasan', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({'ok': true, 'data': _pageJson});
        }, getToken: (refresh) async => 'token'),
      );

      await repository.getInvoices(
        search: 'proveedor',
        dateFrom: '2026-01-01',
        dateTo: '2026-03-31',
      );

      expect(sent['data'], {
        'tipo': 'TODAS',
        'search': 'proveedor',
        'page': 1,
        'pageSize': 20,
        'dateFrom': '2026-01-01',
        'dateTo': '2026-03-31',
      });
    });

    test('getInvoice envía invoiceId y mapea resumen y revisión', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({
            'ok': true,
            'data': {
              ...(_pageJson['items'] as List).first as Map<String, dynamic>,
              'reviewedBy': 'gestor@example.com',
              'reviewedAt': '2026-01-20T12:00:00+01:00',
            },
          });
        }, getToken: (refresh) async => 'token'),
      );

      final detail = await repository.getInvoice('a1');

      expect(sent['action'], 'getInvoice');
      expect(sent['data'], {'invoiceId': 'a1'});
      expect(detail.summary.id, 'a1');
      expect(detail.summary.total, 121);
      expect(detail.reviewedBy, 'gestor@example.com');
      expect(detail.reviewedAt, '2026-01-20T12:00:00+01:00');
    });

    test('una factura sin revisar llega con la revisión vacía', () {
      final detail = InvoiceDetail.fromJson(const {
        'id': 'a1',
        'reviewedBy': null,
      });

      expect(detail.reviewedBy, '');
      expect(detail.reviewedAt, '');
    });

    ApiInvoiceRepository fileRepository(
      String contentBase64, [
      void Function(Map<String, dynamic>)? onSent,
    ]) => ApiInvoiceRepository(
      buildClient((request) async {
        onSent?.call(jsonDecode(request.body) as Map<String, dynamic>);
        return jsonResponse({
          'ok': true,
          'data': {
            'fileId': 'f-1',
            'fileName': 'factura.pdf',
            'mimeType': 'application/pdf',
            'contentBase64': contentBase64,
          },
        });
      }, getToken: (refresh) async => 'token'),
    );

    test('getInvoiceFile envía invoiceId y decodifica el Base64', () async {
      late Map<String, dynamic> sent;
      final repository = fileRepository('JVBERi0x', (body) => sent = body);

      final file = await repository.getInvoiceFile('a1');

      expect(sent['action'], 'getInvoiceFile');
      expect(sent['data'], {'invoiceId': 'a1'});
      expect(file.fileName, 'factura.pdf');
      expect(file.isImage, isFalse);
      expect(utf8.decode(file.bytes), '%PDF-1');
    });

    test('getInvoiceFile con un Base64 roto lanza ApiException', () {
      expect(
        fileRepository('no es base64!').getInvoiceFile('a1'),
        throwsA(isA<ApiException>()),
      );
    });

    test('InvoiceFilter.apiValue coincide con el contrato', () {
      expect(InvoiceFilter.values.map((f) => f.apiValue), [
        'TODAS',
        'EMITIDAS',
        'RECIBIDAS',
        'TICKETS',
      ]);
    });

    test('uploadInvoice envía archivo y mimeType y devuelve los ids', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({
            'ok': true,
            'data': {'uploadId': 'u-1', 'fileId': 'f-1'},
          });
        }, getToken: (refresh) async => 'token'),
      );

      final result = await repository.uploadInvoice(
        fileName: 'factura.pdf',
        mimeType: 'application/pdf',
        contentBase64: 'JVBERi0x',
      );

      expect(sent['action'], 'uploadInvoice');
      expect(sent['data'], {
        'fileName': 'factura.pdf',
        'mimeType': 'application/pdf',
        'contentBase64': 'JVBERi0x',
      });
      expect(result.uploadId, 'u-1');
      expect(result.fileId, 'f-1');
    });

    test('uploadInvoice propaga DUPLICATE como ApiException', () async {
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          return jsonResponse({
            'ok': false,
            'error': {'code': 'DUPLICATE', 'message': 'Ya existe'},
          });
        }, getToken: (refresh) async => 'token'),
      );

      expect(
        repository.uploadInvoice(
          fileName: 'a.jpg',
          mimeType: 'image/jpeg',
          contentBase64: 'x',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.error.code,
            'code',
            ApiErrorCode.duplicate,
          ),
        ),
      );
    });

    test('getUploadStatus envía el uploadId y mapea el estado', () async {
      late Map<String, dynamic> sent;
      final repository = ApiInvoiceRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({
            'ok': true,
            'data': {
              'uploadId': 'u-1',
              'fileId': 'f-1',
              'status': 'EN_COLA',
              'notes': '',
              'updatedAt': '2026-11-15T10:05:00+01:00',
            },
          });
        }, getToken: (refresh) async => 'token'),
      );

      final status = await repository.getUploadStatus('u-1');

      expect(sent['action'], 'getUploadStatus');
      expect(sent['data'], {'uploadId': 'u-1'});
      expect(status.status, UploadState.enCola);
    });
  });
}
