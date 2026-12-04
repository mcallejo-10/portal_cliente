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
