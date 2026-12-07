import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/styles/app_styles.dart';

extension InvoiceStatusUi on InvoiceStatus {
  String get label => switch (this) {
    InvoiceStatus.revisado => 'Revisada',
    InvoiceStatus.revisionNeeded => 'En revisión',
    InvoiceStatus.noFactura => 'No es factura',
    InvoiceStatus.ok => 'Procesada, pendiente de revisión',
    InvoiceStatus.unknown => 'Estado desconocido',
  };

  Color get color => switch (this) {
    InvoiceStatus.revisado => AppStyles.successColor,
    InvoiceStatus.revisionNeeded => AppStyles.warningColor,
    InvoiceStatus.noFactura => AppStyles.unknownColor,
    InvoiceStatus.ok => AppStyles.infoColor,
    InvoiceStatus.unknown => AppStyles.unknownColor,
  };
}

/// Texto, icono y color del tipo de factura (emitida, recibida, ticket).
extension InvoiceTypeUi on InvoiceType {
  String get label => switch (this) {
    InvoiceType.emitida => 'Emitida',
    InvoiceType.recibida => 'Recibida',
    InvoiceType.ticket => 'Ticket',
    InvoiceType.unknown => 'Factura',
  };

  IconData get icon => switch (this) {
    InvoiceType.emitida => Icons.call_made,
    InvoiceType.recibida => Icons.call_received,
    InvoiceType.ticket => Icons.receipt_long_outlined,
    InvoiceType.unknown => Icons.description_outlined,
  };

  Color get color => switch (this) {
    InvoiceType.emitida => AppStyles.successColor,
    InvoiceType.recibida => AppStyles.primaryColor,
    InvoiceType.ticket => AppStyles.infoColor,
    InvoiceType.unknown => AppStyles.unknownColor,
  };
}

/// Texto de cada chip de filtro del listado.
extension InvoiceFilterUi on InvoiceFilter {
  String get label => switch (this) {
    InvoiceFilter.todas => 'Todas',
    InvoiceFilter.emitidas => 'Emitidas',
    InvoiceFilter.recibidas => 'Recibidas',
    InvoiceFilter.tickets => 'Tickets',
  };
}
