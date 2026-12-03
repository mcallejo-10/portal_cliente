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
}
