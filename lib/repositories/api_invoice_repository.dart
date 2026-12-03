import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/services/api_client.dart';

class ApiInvoiceRepository extends InvoiceRepository {
  ApiInvoiceRepository(this._client);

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
}
