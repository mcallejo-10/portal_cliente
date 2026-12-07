import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/formatters.dart';
import 'package:portal_cliente/utils/invoice_ui.dart';
import 'package:portal_cliente/widgets/status_badge.dart';

/// Tarjeta de una factura en el listado: tipo, contraparte, estado, fecha e
/// importe. No navega ni lee providers: quien la usa decide qué hace [onTap].
class InvoiceCard extends StatelessWidget {
  const InvoiceCard({super.key, required this.invoice, this.onTap});

  final InvoiceSummary invoice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final type = invoice.type;
    final isIncome = type == InvoiceType.emitida;
    final reference = _reference();
    final amountNote = _amountNote();

    return Card(
      shape: AppStyles.cardShape,
      elevation: AppStyles.cardElevation,
      margin: EdgeInsets.zero,
      // Recorta el efecto de pulsación del InkWell en las esquinas.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppStyles.spacing16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TypeCircle(icon: type.icon, color: type.color),
              const SizedBox(width: AppStyles.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatName(invoice.counterparty.name),
                            style: AppStyles.subheadingStyle.copyWith(
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppStyles.spacing8),
                        StatusBadge(label: type.label, color: type.color),
                      ],
                    ),
                    if (reference != null) ...[
                      AppStyles.tinySeparator,
                      _InfoChip(reference),
                    ],
                    AppStyles.smallSeparator,
                    // Wrap en vez de Row: con letra grande o pantalla estrecha,
                    // el importe baja a otra línea en lugar de desbordar.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppStyles.spacing8,
                      runSpacing: AppStyles.spacing8,
                      children: [
                        Wrap(
                          spacing: AppStyles.spacing8,
                          runSpacing: AppStyles.spacing4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusBadge(
                              label: invoice.status.label,
                              color: invoice.status.color,
                            ),
                            Text(
                              formatDate(invoice.issueDate),
                              style: AppStyles.bodySmall,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isIncome ? '+ ' : ''}'
                              '${formatMoney(invoice.total, currency: invoice.currency)}',
                              style: AppStyles.subheadingStyle.copyWith(
                                fontSize: 16,
                                color: isIncome
                                    ? AppStyles.successColor
                                    : AppStyles.textSecondary,
                              ),
                            ),
                            if (amountNote != null)
                              Text(amountNote, style: AppStyles.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Texto del chip gris: el NIF y, si no lo hay (p. ej. un ticket), el número.
  String? _reference() {
    if (invoice.counterparty.nif.isNotEmpty) {
      return 'NIF: ${invoice.counterparty.nif}';
    }
    if (invoice.number.isNotEmpty) return 'Nº ${invoice.number}';
    return null;
  }

  /// Línea pequeña bajo el importe. El tipo de IVA no viene en la API: se
  /// calcula como `vat / base`.
  String? _amountNote() {
    if (invoice.type == InvoiceType.ticket) return 'Gasto directo';
    if (invoice.base > 0 && invoice.vat > 0) {
      final rate = (invoice.vat / invoice.base * 100).round();
      return 'IVA $rate% incl.';
    }
    return null;
  }
}

/// Icono del tipo sobre un círculo del mismo color muy claro.
class _TypeCircle extends StatelessWidget {
  const _TypeCircle({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppStyles.iconCircleSize,
      height: AppStyles.iconCircleSize,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: AppStyles.iconInCircleSize, color: color),
    );
  }
}

/// Chip gris con un dato de referencia (NIF o número).
class _InfoChip extends StatelessWidget {
  const _InfoChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppStyles.spacing8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: AppStyles.inputFillColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: AppStyles.captionStyle),
    );
  }
}
