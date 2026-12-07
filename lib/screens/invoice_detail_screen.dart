import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/utils/formatters.dart';

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoice});

  /// Resumen que viene del listado: permite pintar al instante. El `id` servirá
  /// para pedir el detalle completo (`getInvoice`).
  final InvoiceSummary invoice;

  @override
  InvoiceDetailScreenState createState() => InvoiceDetailScreenState();
}

class InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de factura')),
      // Provisional: se sustituirá por el diseño del detalle (Fase 5).
      body: Center(
        child: Text(
          '${formatName(invoice.counterparty.name)}\n'
          '${formatMoney(invoice.total, currency: invoice.currency)}',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
