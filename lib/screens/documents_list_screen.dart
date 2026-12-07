import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/screens/invoice_detail_screen.dart';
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

  /// Espera tras la última tecla antes de buscar. Sin ella, cada letra lanzaría
  /// una petición y se gastaría el límite de 120 por minuto de la API.
  static const Duration _searchDebounce = Duration(milliseconds: 400);

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // El provider vive toda la app: si ya tenía una búsqueda, el campo la
    // muestra en vez de aparecer vacío.
    _searchController.text = context.read<InvoicesProvider>().search;
    // load() llama a notifyListeners(), y eso no se puede hacer mientras se
    // construye el árbol: se espera al primer frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InvoicesProvider>().load();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreThreshold) {
      context.read<InvoicesProvider>().loadNextPage();
    }
  }

  void _onSearchChanged(String text) {
    // Cada tecla descarta el aviso anterior y arranca uno nuevo: la búsqueda
    // solo sale cuando se deja de escribir.
    _debounce?.cancel();
    _debounce = Timer(_searchDebounce, () {
      if (mounted) context.read<InvoicesProvider>().setSearch(text);
    });
    // Redibuja para mostrar u ocultar el botón de borrar.
    setState(() {});
  }

  /// Buscar ya, sin esperar al debounce (tecla "buscar" o botón de borrar).
  void _searchNow(String text) {
    _debounce?.cancel();
    context.read<InvoicesProvider>().setSearch(text);
  }

  void _clearSearch() {
    _searchController.clear();
    _searchNow('');
    setState(() {});
  }

  /// La tarjeta no sabe navegar: la pantalla decide qué hace el toque.
  void _openDetail(InvoiceSummary invoice) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoice: invoice)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvoicesProvider>();

    return Scaffold(
      appBar: PortalAppBar(
        title: 'Documentos',
        onAvatarPressed: widget.onAvatarPressed,
      ),
      // El buscador y los chips van fuera del switch: tienen que seguir
      // visibles cuando la lista está vacía, cargando o en error (si no, al
      // filtrar sin resultados no habría forma de volver a "Todas"), y el
      // campo no puede reconstruirse al cargar o perdería el foco y el teclado.
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppStyles.spacing16,
              AppStyles.spacing12,
              AppStyles.spacing16,
              0,
            ),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              style: AppStyles.inputTextStyle,
              onChanged: _onSearchChanged,
              onSubmitted: _searchNow,
              decoration: AppStyles.inputDecoration(
                hintText: 'Buscar por cliente, proveedor, NIF...',
                prefixIcon: Icons.search,
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Borrar búsqueda',
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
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
                        subtitle:
                            provider.filter == InvoiceFilter.todas &&
                                provider.search.isEmpty
                            ? null
                            : 'Prueba con otro filtro o búsqueda',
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
            child: InvoiceCard(
              invoice: items[itemIndex],
              onTap: () => _openDetail(items[itemIndex]),
            ),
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
