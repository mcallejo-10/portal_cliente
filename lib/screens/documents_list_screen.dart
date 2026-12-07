import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/invoice_ui.dart';
import 'package:portal_cliente/widgets/invoice_card.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';
import 'package:portal_cliente/widgets/state_views.dart';
import 'package:provider/provider.dart';

class DocumentsListScreen extends StatefulWidget {
  const DocumentsListScreen({super.key, this.onAvatarPressed});

  /// Lo pasa HomeScreen: al tocar el avatar, cambia a la pestaña Perfil.
  final VoidCallback? onAvatarPressed;

  @override
  DocumentsListScreenState createState() => DocumentsListScreenState();
}

class DocumentsListScreenState extends State<DocumentsListScreen> {
  /// Distancia al final de la lista (en píxeles) a la que se pide la
  /// página siguiente.
  static const double _loadMoreThreshold = 200;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // load() llama a notifyListeners(), y eso no se puede hacer mientras se
    // construye el árbol: se espera al primer frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InvoicesProvider>().load();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreThreshold) {
      context.read<InvoicesProvider>().loadNextPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvoicesProvider>();

    return Scaffold(
      appBar: PortalAppBar(
        title: 'Documentos',
        onAvatarPressed: widget.onAvatarPressed,
      ),
      // Los chips van fuera del switch: tienen que seguir visibles cuando la
      // lista está vacía, cargando o en error. Si no, al filtrar sin
      // resultados no habría forma de volver a "Todas".
      body: Column(
        children: [
          _FilterChips(
            selected: provider.filter,
            onSelected: provider.setFilter,
          ),
          Expanded(
            child: switch (provider.state) {
              InvoicesState.loading => const LoadingView(),
              InvoicesState.error => ErrorView(
                message: provider.errorMessage ?? 'Ha ocurrido un error',
                onRetry: provider.load,
              ),
              InvoicesState.loaded =>
                provider.items.isEmpty
                    ? EmptyView(
                        title: 'No hay documentos',
                        subtitle: provider.filter == InvoiceFilter.todas
                            ? null
                            : 'Prueba con otro filtro',
                      )
                    : _buildList(provider),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildList(InvoicesProvider provider) {
    final items = provider.items;
    // Posición 0: contador. Después, las facturas. Al final, el indicador de
    // "cargando más" mientras se pide la página siguiente.
    final itemCount = 1 + items.length + (provider.isLoadingMore ? 1 : 0);

    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: ListView.builder(
        controller: _scrollController,
        // Siempre desplazable, para poder tirar a recargar con pocas facturas.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppStyles.spacing16),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppStyles.spacing12),
              child: Text(
                provider.total == 1
                    ? '1 documento'
                    : '${provider.total} documentos',
                style: AppStyles.bodySmall,
              ),
            );
          }
          final itemIndex = index - 1;
          if (itemIndex >= items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppStyles.spacing16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: AppStyles.spacing12),
            child: InvoiceCard(invoice: items[itemIndex]),
          );
        },
      ),
    );
  }
}

/// Fila de chips para filtrar por tipo de factura. Se desplaza en horizontal
/// si no caben (pantalla estrecha o letra grande).
class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final InvoiceFilter selected;
  final ValueChanged<InvoiceFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppStyles.spacing16,
        vertical: AppStyles.spacing12,
      ),
      child: Row(
        children: [
          for (final filter in InvoiceFilter.values) ...[
            ChoiceChip(
              label: Text(filter.label),
              selected: filter == selected,
              onSelected: (_) => onSelected(filter),
              showCheckmark: false,
              selectedColor: AppStyles.primaryColor,
              backgroundColor: AppStyles.surfaceWhite,
              labelStyle: AppStyles.labelStyle.copyWith(
                color: filter == selected
                    ? AppStyles.surfaceWhite
                    : AppStyles.textSecondary,
              ),
              side: BorderSide(
                color: filter == selected
                    ? AppStyles.primaryColor
                    : AppStyles.borderColor,
              ),
            ),
            if (filter != InvoiceFilter.values.last)
              const SizedBox(width: AppStyles.spacing8),
          ],
        ],
      ),
    );
  }
}
