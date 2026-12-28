import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/styles/app_styles.dart';

extension InvoiceStatusUi on InvoiceStatus {
  String get label => switch (this) {
    InvoiceStatus.revisado => 'Revisada',
    InvoiceStatus.revisionNeeded => 'En revisión',
    InvoiceStatus.noFactura => 'No es factura',
    InvoiceStatus.ok => 'Por validar',
    InvoiceStatus.unknown => 'Estado desconocido',
  };

  Color get color => switch (this) {
    InvoiceStatus.revisado => AppStyles.successColor,
    InvoiceStatus.revisionNeeded => AppStyles.warningColor,
    InvoiceStatus.noFactura => AppStyles.unknownColor,
    InvoiceStatus.ok => AppStyles.infoColor,
    InvoiceStatus.unknown => AppStyles.unknownColor,
  };

  /// Qué significa el estado para el cliente. Se muestra en el detalle.
  String? get description => switch (this) {
    InvoiceStatus.revisado => 'Tu gestor ha comprobado los datos.',
    InvoiceStatus.revisionNeeded =>
      'Tu gestor tiene que revisar los datos. Pueden cambiar.',
    InvoiceStatus.noFactura => 'Este documento no cuenta como factura.',
    InvoiceStatus.ok =>
      'Pendiente de que tu gestor valide los datos. Pueden cambiar.',
    InvoiceStatus.unknown => null,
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

  /// Quién es la otra parte: a quién se factura o quién nos factura.
  String get counterpartyLabel => switch (this) {
    InvoiceType.emitida => 'Cliente',
    InvoiceType.recibida || InvoiceType.ticket => 'Proveedor',
    InvoiceType.unknown => 'Cliente o proveedor',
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
