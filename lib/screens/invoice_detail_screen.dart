import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/screens/invoice_image_screen.dart';
import 'package:portal_cliente/services/api_exception.dart';
import 'package:portal_cliente/services/auth_exception.dart';
import 'package:portal_cliente/services/document_opener.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/formatters.dart';
import 'package:portal_cliente/utils/invoice_ui.dart';
import 'package:portal_cliente/widgets/icon_circle.dart';
import 'package:portal_cliente/widgets/section_card.dart';
import 'package:portal_cliente/widgets/state_views.dart';
import 'package:portal_cliente/widgets/status_badge.dart';
import 'package:provider/provider.dart';

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoice});

  /// Resumen que viene del listado: permite pintar al instante mientras se
  /// pide el detalle completo (`getInvoice`).
  final InvoiceSummary invoice;

  @override
  InvoiceDetailScreenState createState() => InvoiceDetailScreenState();
}

class InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  // Estado local y no un provider: solo lo usa esta pantalla y desaparece al
  // cerrarla, así que no hay nada que vaciar al cerrar sesión.
  InvoiceDetail? _detail;
  String? _errorMessage;
  bool _notFound = false;

  /// Documento ya descargado: volver a abrirlo no repite la espera.
  InvoiceFile? _file;
  bool _openingDocument = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final detail = await context.read<InvoiceRepository>().getInvoice(
        widget.invoice.id,
      );
      // Se puede volver atrás antes de que llegue la respuesta.
      if (!mounted) return;
      setState(() => _detail = detail);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _notFound = e.error.code == ApiErrorCode.notFound;
        _errorMessage = e.message;
      });
    } on AuthException catch (e) {
      // Puede saltar al pedir el token (por ejemplo, sin red).
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    }
  }

  void _retry() {
    setState(() => _errorMessage = null);
    _fetch();
  }

  /// Descarga el documento (solo la primera vez) y lo muestra: las fotos en la
  /// app, y el PDF con el visor del móvil.
  Future<void> _openDocument() async {
    setState(() => _openingDocument = true);
    try {
      final file = _file ??= await context
          .read<InvoiceRepository>()
          .getInvoiceFile(widget.invoice.id);
      // Si se ha vuelto atrás durante la descarga, no se abre nada.
      if (!mounted) return;

      if (file.isImage) {
        // Sin await: el botón se libera ya, no al cerrar la foto.
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => InvoiceImageScreen(bytes: file.bytes),
          ),
        );
        return;
      }

      final result = await context.read<DocumentOpener>().open(
        fileName: file.fileName,
        mimeType: file.mimeType,
        bytes: file.bytes,
      );
      switch (result) {
        case OpenDocumentResult.opened:
          break;
        case OpenDocumentResult.noApp:
          _showMessage('No tienes ninguna app para abrir este documento');
        case OpenDocumentResult.failed:
          _showMessage('No se ha podido abrir el documento');
      }
    } on ApiException catch (e) {
      _showMessage(
        e.error.code == ApiErrorCode.notFound
            ? 'El documento no está disponible'
            : e.message,
      );
    } on AuthException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _openingDocument = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detalle de factura',
          style: AppStyles.appBarTitleStyle,
        ),
      ),
      body: _notFound
          ? const EmptyView(
              title: 'Factura no disponible',
              subtitle:
                  'Vuelve al listado y desliza hacia abajo '
                  'para actualizarlo.',
              icon: Icons.search_off,
            )
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    // Manda el detalle, que es más reciente; mientras no llega, el resumen.
    final invoice = _detail?.summary ?? widget.invoice;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeaderCard(invoice: invoice),
            AppStyles.mediumSeparator,
            if (invoice.hasPdf) ...[
              _DocumentButton(
                loading: _openingDocument,
                onPressed: _openDocument,
              ),
              AppStyles.mediumSeparator,
            ],
            _ReviewCard(
              status: invoice.status,
              detail: _detail,
              errorMessage: _errorMessage,
              onRetry: _retry,
            ),
            AppStyles.mediumSeparator,
            _CounterpartyCard(invoice: invoice),
            AppStyles.mediumSeparator,
            _BreakdownCard(invoice: invoice),
          ],
        ),
      ),
    );
  }
}

/// Tipo, número e importe total destacado.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.invoice});

  final InvoiceSummary invoice;

  @override
  Widget build(BuildContext context) {
    final type = invoice.type;
    return SectionCard(
      child: Row(
        children: [
          IconCircle(type.icon, color: type.color),
          const SizedBox(width: AppStyles.spacing16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusBadge(label: type.label, color: type.color),
                AppStyles.smallSeparator,
                Text(
                  formatMoney(invoice.total, currency: invoice.currency),
                  style: AppStyles.displayMedium,
                ),
                if (invoice.number.isNotEmpty)
                  Text('Nº ${invoice.number}', style: AppStyles.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentButton extends StatelessWidget {
  const _DocumentButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppStyles.buttonHeight),
      child: FilledButton.icon(
        style: AppStyles.primaryButtonStyle,
        onPressed: loading ? null : onPressed,
        icon: loading
            ? const SizedBox(
                width: AppStyles.buttonIconSize,
                height: AppStyles.buttonIconSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppStyles.surfaceWhite,
                ),
              )
            : const Icon(
                Icons.description_outlined,
                size: AppStyles.buttonIconSize,
              ),
        label: Text(loading ? 'Descargando…' : 'Ver documento'),
      ),
    );
  }
}

/// Estado de la revisión. Es el único bloque que depende de `getInvoice`: la
/// carga y el error se muestran aquí para no tapar los datos del listado.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.status,
    required this.detail,
    required this.errorMessage,
    required this.onRetry,
  });

  final InvoiceStatus status;
  final InvoiceDetail? detail;
  final String? errorMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    final errorMessage = this.errorMessage;
    final description = status.description;

    return SectionCard(
      title: 'Revisión',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppStyles.tinySeparator,
          StatusBadge(label: status.label, color: status.color),
          if (description != null) ...[
            AppStyles.smallSeparator,
            Text(description, style: AppStyles.bodyStyle),
          ],
          if (detail != null) ...[
            if (detail.reviewedBy.isNotEmpty)
              _DataRow(label: 'Revisada por', value: detail.reviewedBy),
            if (detail.reviewedAt.isNotEmpty)
              _DataRow(
                label: 'Fecha de revisión',
                value: formatDate(detail.reviewedAt),
              ),
          ] else if (errorMessage != null) ...[
            AppStyles.smallSeparator,
            Text(
              errorMessage,
              style: AppStyles.bodySmall.copyWith(color: AppStyles.errorColor),
            ),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ] else ...[
            AppStyles.smallSeparator,
            const LinearProgressIndicator(
              semanticsLabel: 'Cargando la revisión',
            ),
          ],
        ],
      ),
    );
  }
}

class _CounterpartyCard extends StatelessWidget {
  const _CounterpartyCard({required this.invoice});

  final InvoiceSummary invoice;

  @override
  Widget build(BuildContext context) {
    final counterparty = invoice.counterparty;
    return SectionCard(
      title: invoice.type.counterpartyLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(formatName(counterparty.name), style: AppStyles.headingSmall),
          if (counterparty.nif.isNotEmpty)
            Text('NIF: ${counterparty.nif}', style: AppStyles.bodySmall),
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({required this.invoice});

  final InvoiceSummary invoice;

  @override
  Widget build(BuildContext context) {
    String money(double amount) =>
        formatMoney(amount, currency: invoice.currency);

    // Muchos tickets llegan sin base, y el modelo la guarda como 0. Escribir
    // "0,00 €" sería dar por bueno un dato que no tenemos.
    final baseMissing = invoice.base == 0 && invoice.total != 0;
    const missing = 'No disponible';

    return SectionCard(
      title: 'Desglose',
      child: Column(
        children: [
          _DataRow(label: 'Fecha', value: formatDate(invoice.issueDate)),
          _DataRow(
            label: 'Base imponible',
            value: baseMissing ? missing : money(invoice.base),
          ),
          _DataRow(
            label: 'Cuota de IVA',
            value: baseMissing && invoice.vat == 0
                ? missing
                : money(invoice.vat),
          ),
          // La retención resta del total; la mayoría de facturas no la llevan.
          if (invoice.irpf != 0)
            _DataRow(label: 'Retención de IRPF', value: money(-invoice.irpf)),
          const Divider(color: AppStyles.dividerColor),
          _DataRow(
            label: 'Total',
            value: money(invoice.total),
            style: AppStyles.headingSmall,
          ),
        ],
      ),
    );
  }
}

/// Fila con la etiqueta a la izquierda y el valor a la derecha. Los dos
/// textos pueden partirse en varias líneas si la letra es grande.
class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.label,
    required this.value,
    this.style = AppStyles.bodyStyle,
  });

  final String label;
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppStyles.spacing4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppStyles.spacing16),
          Expanded(
            child: Text(value, style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
