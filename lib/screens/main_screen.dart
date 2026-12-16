import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/dashboard_model.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/providers/dashboard_provider.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/formatters.dart';
import 'package:portal_cliente/widgets/icon_circle.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';
import 'package:portal_cliente/widgets/state_views.dart';
import 'package:provider/provider.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.onAvatarPressed});

  /// Lo pasa HomeScreen: al tocar el avatar, cambia a la pestaña Perfil.
  final VoidCallback? onAvatarPressed;

  @override
  MainScreenState createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  @override
  void initState() {
    super.initState();
    // load() llama a notifyListeners(), y eso no se puede hacer mientras se
    // construye el árbol: se espera al primer frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DashboardProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final profile = context.watch<SessionProvider>().profile;

    return Scaffold(
      appBar: PortalAppBar(
        title: 'Inicio',
        onAvatarPressed: widget.onAvatarPressed,
      ),
      body: switch (provider.state) {
        DashboardState.loading => const LoadingView(),
        DashboardState.error => ErrorView(
          message: provider.errorMessage ?? 'Ha ocurrido un error',
          onRetry: provider.load,
        ),
        // En loaded siempre hay dashboard: el ! es seguro.
        DashboardState.loaded => _buildLoadedView(
          provider,
          provider.dashboard!,
          profile,
        ),
      },
    );
  }

  Widget _buildLoadedView(
    DashboardProvider provider,
    Dashboard dashboard,
    PortalProfile? profile,
  ) {
    // Se cuentan facturas, no dinero: aquí sí se pueden sumar los dos bloques.
    final nonEurCount =
        dashboard.confirmed.nonEurCount + dashboard.provisional.nonEurCount;

    final reviewedCount = dashboard.confirmed.invoiceCount;
    final pendingCount = dashboard.provisional.invoiceCount;

    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: ListView(
        // Siempre desplazable: si las tarjetas caben en pantalla, sin esto no
        // se podría tirar hacia abajo para recargar.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppStyles.spacing16),
        children: [
          _Header(
            name: profile?.client.name ?? '',
            quarterLabel: dashboard.period.quarterLabel,
          ),
          const SizedBox(height: AppStyles.spacing16),
          if (nonEurCount > 0) ...[
            _NonEurWarning(nonEurCount: nonEurCount),
            const SizedBox(height: AppStyles.spacing16),
          ],
          _VatCard(
            confirmed: dashboard.confirmed,
            provisional: dashboard.provisional,
            quarterLabel: dashboard.period.quarterLabel,
          ),
          const SizedBox(height: AppStyles.spacing16),
          _CloseCard(period: dashboard.period),
          const SizedBox(height: AppStyles.spacing16),
          // IntrinsicHeight + stretch: las dos tarjetas miden lo que la más alta.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.receipt_long,
                    title: 'Facturas subidas',
                    subtitle: 'Este trimestre',
                    trailing: Text(
                      '${reviewedCount + pendingCount}',
                      style: AppStyles.headingMedium.copyWith(
                        color: AppStyles.primaryColor,
                      ),
                    ),
                    child: _InvoiceProgress(
                      reviewed: reviewedCount,
                      pending: pendingCount,
                    ),
                  ),
                ),
                const SizedBox(width: AppStyles.spacing8),
                Expanded(
                  child: _StatCard(
                    icon: Icons.payments,
                    title: 'Gastos trimestre',
                    subtitle: 'Revisados, sin IVA',
                    trailing: Icon(
                      Icons.timeline,
                      color: AppStyles.primaryColor,
                      size: AppStyles.iconSize,
                    ),
                    child:
                        // Si el importe no cabe, se encoge en vez de desbordarse.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatMoney(dashboard.confirmed.expenses),
                            style: AppStyles.headingMedium,
                          ),
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta pequeña del dashboard: icono y [trailing] arriba, título y
/// subtítulo en medio, y [child] (el dato principal) abajo del todo.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// Arriba a la derecha, junto al icono. null: no se muestra nada.
  final Widget? trailing;

  /// Pie de la tarjeta: el dato principal (barra, importe...).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppStyles.surfaceWhite,
      shape: AppStyles.highlightCardShape,
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [IconCircle(icon), const Spacer(), ?trailing]),
            const SizedBox(height: AppStyles.spacing12),
            Text(title, style: AppStyles.headingSmall),
            Text(subtitle, style: AppStyles.captionStyle),
            const SizedBox(height: AppStyles.spacing12),
            // Empuja el pie hacia abajo: con IntrinsicHeight las dos tarjetas
            // miden lo mismo y así sus pies quedan alineados.
            const Spacer(),
            child,
          ],
        ),
      ),
    );
  }
}

/// Leyenda (revisadas / pendientes) y barra con la proporción revisada.
class _InvoiceProgress extends StatelessWidget {
  const _InvoiceProgress({required this.reviewed, required this.pending});

  final int reviewed;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final total = reviewed + pending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wrap: si no caben en una línea, la segunda baja en vez de desbordar.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppStyles.spacing8,
          runSpacing: AppStyles.spacing4,
          children: [
            _LegendItem(color: AppStyles.successColor, text: '$reviewed proc.'),
            _LegendItem(color: AppStyles.warningColor, text: '$pending pend.'),
          ],
        ),
        const SizedBox(height: AppStyles.spacing8),
        LinearProgressIndicator(
          value: total == 0 ? 0 : reviewed / total,
          minHeight: 6,
          borderRadius: BorderRadius.circular(999),
          color: AppStyles.successColor,
          // Sin facturas la barra queda gris, no ámbar: no hay nada pendiente.
          backgroundColor: pending == 0
              ? AppStyles.dividerColor
              : AppStyles.warningColor.withValues(alpha: 0.3),
        ),
      ],
    );
  }
}

/// Punto de color y texto corto, para la leyenda de la barra.
class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 8, color: color),
        const SizedBox(width: AppStyles.spacing4),
        Text(
          text,
          style: AppStyles.bodySmall.copyWith(color: AppStyles.textTertiary),
        ),
      ],
    );
  }
}

/// Tarjeta azul de cierre: cuántos días quedan para cerrar el trimestre (hasta
/// entonces se pueden subir facturas) y el plazo para presentar el IVA.
class _CloseCard extends StatelessWidget {
  const _CloseCard({required this.period});

  final DashboardPeriod period;

  @override
  Widget build(BuildContext context) {
    final title = period.quarterLabel.isEmpty
        ? 'Cierre del trimestre'
        : 'Cierre del ${period.quarterLabel}';

    return Card(
      color: AppStyles.surfaceBlue,
      elevation: 0,
      shape: AppStyles.highlightCardShape,
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.alarm, color: AppStyles.primaryColor, size: 28),
            const SizedBox(width: AppStyles.spacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(title, style: AppStyles.headingSmall),
                      ),
                      const SizedBox(width: AppStyles.spacing8),
                      // Flexible: con letra grande, la pastilla puede partirse
                      // en dos líneas en vez de empujar fuera de la tarjeta.
                      Flexible(
                        child: _DaysBadge(_daysLeft(period.daysToClose)),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppStyles.spacing4),
                  // Text.rich: un solo texto con trozos de estilos distintos.
                  Text.rich(
                    TextSpan(
                      style: AppStyles.bodyStyle.copyWith(
                        color: AppStyles.textTertiary,
                      ),
                      children: [
                        const TextSpan(
                          text:
                              'Plazo límite para subir facturas y '
                              'justificantes: ',
                        ),
                        TextSpan(
                          text: formatDayMonth(period.dateTo),
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            color: AppStyles.textPrimary,
                          ),
                        ),
                        const TextSpan(
                          text:
                              '. Asegura tus deducciones antes de la '
                              'liquidación.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppStyles.spacing8),
                  Text(
                    'Presentación del IVA: hasta el '
                    '${formatDayMonth(period.filingDeadline)}',
                    style: AppStyles.captionStyle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pastilla blanca con los días que quedan ("Quedan 6 días").
class _DaysBadge extends StatelessWidget {
  const _DaysBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppStyles.spacing8,
        vertical: AppStyles.spacing4,
      ),
      decoration: const BoxDecoration(
        color: AppStyles.surfaceWhite,
        borderRadius: AppStyles.chipBorderRadius,
      ),
      child: Text(
        text,
        style: AppStyles.captionStyle.copyWith(
          color: AppStyles.primaryColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Aviso de facturas en otra divisa: se cuentan, pero sus importes no están
/// sumados en las cifras del trimestre.
class _NonEurWarning extends StatelessWidget {
  const _NonEurWarning({required this.nonEurCount});

  final int nonEurCount;

  @override
  Widget build(BuildContext context) {
    final message = nonEurCount == 1
        ? '1 factura en otra divisa no está incluida en estos importes.'
        : '$nonEurCount facturas en otra divisa no están incluidas en '
              'estos importes.';

    return Card(
      color: AppStyles.backgroundWarning,
      shape: AppStyles.cardShape,
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Row(
          // Si el texto ocupa dos líneas, el icono se queda arriba.
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.currency_exchange, color: AppStyles.warningColor),
            const SizedBox(width: AppStyles.spacing8),
            Expanded(child: Text(message, style: AppStyles.bodyStyle)),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta principal: IVA estimado del trimestre. Suma las facturas revisadas
/// y las pendientes, para que una factura subida se note enseguida; la barra
/// muestra qué parte del IVA repercutido cubre el soportado.
class _VatCard extends StatelessWidget {
  const _VatCard({
    required this.confirmed,
    required this.provisional,
    required this.quarterLabel,
  });

  final DashboardTotals confirmed;
  final DashboardTotals provisional;
  final String quarterLabel;

  @override
  Widget build(BuildContext context) {
    // Texto y color dependen del signo; se calculan antes del return porque
    // dentro de un widget solo caben expresiones, no un if con llaves.
    final output = confirmed.outputVat + provisional.outputVat;
    final deductible = confirmed.deductibleVat + provisional.deductibleVat;
    final balance = output - deductible;
    // Sin IVA repercutido no se puede dividir: si hay gastos, está todo cubierto.
    final covered = output > 0
        ? (deductible / output).clamp(0.0, 1.0)
        : (deductible > 0 ? 1.0 : 0.0);

    final toPay = balance >= 0;
    final balanceLabel = toPay ? 'A ingresar' : 'A compensar';
    final balanceColor = toPay
        ? AppStyles.warningColor
        : AppStyles.successColor;

    return Card(
      shape: AppStyles.cardShape,

      child: Padding(
        padding: const EdgeInsets.all(AppStyles.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pie_chart_outline,
                  size: AppStyles.iconInCircleSize,
                  color: AppStyles.primaryColor,
                ),
                const SizedBox(width: AppStyles.spacing8),
                // El título se corta con "…" si no cabe; el % se ve entero.
                Expanded(
                  child: Text(
                    'Deducción estimada $quarterLabel',
                    style: AppStyles.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppStyles.spacing8),
                Text(
                  '${(covered * 100).round()} % cubierto',
                  style: AppStyles.successStyle,
                ),
              ],
            ),
            const SizedBox(height: AppStyles.spacing12),
            LinearProgressIndicator(
              value: covered,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: AppStyles.primaryColor,
              backgroundColor: AppStyles.primaryColor.withValues(alpha: 0.12),
            ),

            AppStyles.smallSeparator,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Repercutido ${formatMoney(output)}',
                    style: AppStyles.bodySmall,
                  ),
                ),
                const SizedBox(width: AppStyles.spacing16),
                Expanded(
                  child: Text(
                    'Soportado ${formatMoney(deductible)}',
                    textAlign: TextAlign.end,
                    style: AppStyles.bodySmall,
                  ),
                ),
              ],
            ),
            AppStyles.mediumSeparator,
            _AmountRow(
              label: balanceLabel,
              // En positivo: la etiqueta ya dice hacia dónde va el dinero.
              amount: balance.abs(),
              style: AppStyles.headingSmall.copyWith(color: balanceColor),
            ),

            const Text(
              'Cálculo orientativo. La cifra final la confirma tu gestoría '
              'al cerrar el trimestre.',
              style: AppStyles.captionStyle,
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.style = AppStyles.bodySmall,
  });

  final String label;
  final double amount;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(label, style: style, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: AppStyles.spacing8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,

            child: Text(formatMoney(amount), style: style),
          ),
        ),
      ],
    );
  }
}

/// Chip del trimestre y saludo con el nombre del cliente.
class _Header extends StatelessWidget {
  const _Header({required this.name, required this.quarterLabel});

  final String name;
  final String quarterLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppStyles.spacing8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (quarterLabel.isNotEmpty) ...[
            Chip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.circle,
                    size: 8,
                    color: AppStyles.primaryColor,
                  ),
                  const SizedBox(width: AppStyles.spacing8),
                  Flexible(
                    child: Text(
                      'Trimestre $quarterLabel',
                      style: AppStyles.chipStyle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              backgroundColor: AppStyles.backgroundChip,
              side: AppStyles.chipBorderSide,
              padding: AppStyles.chipPadding,
              shape: const RoundedRectangleBorder(
                borderRadius: AppStyles.chipBorderRadius,
              ),
              // El chip no se toca: sin el hueco extra de 48 px para el dedo.
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(height: AppStyles.spacing8),
          ],
          Text(
            name.isEmpty ? 'Hola' : 'Hola, ${formatName(name)}',
            style: AppStyles.subheadingStyle,
          ),
        ],
      ),
    );
  }
}

/// Texto de la pastilla de días. `<= 0` por si llegara un negativo.
String _daysLeft(int days) {
  if (days <= 0) return 'Cierra hoy';
  if (days == 1) return 'Queda 1 día';
  return 'Quedan $days días';
}
