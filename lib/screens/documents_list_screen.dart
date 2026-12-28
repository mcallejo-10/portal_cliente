import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/models/invoice_model.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/providers/upload_provider.dart';
import 'package:portal_cliente/screens/invoice_detail_screen.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:portal_cliente/utils/invoice_ui.dart';
import 'package:portal_cliente/utils/upload_validation.dart';
import 'package:portal_cliente/widgets/invoice_card.dart';
import 'package:portal_cliente/widgets/portal_app_bar.dart';
import 'package:portal_cliente/widgets/state_views.dart';
import 'package:portal_cliente/widgets/upload_source_sheet.dart';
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
  final ImagePicker _picker = ImagePicker();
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

  /// Botón +: elige origen, coge el archivo, lo valida y lo sube. Cómo va la
  /// subida lo cuenta el UploadProvider (aviso bajo los chips).
  Future<void> _pickInvoice() async {
    final source = await showUploadSourceSheet(context);
    if (source == null) return; // Hoja cerrada sin elegir.

    final String name;
    final Uint8List bytes;
    try {
      final file = await _pickFile(source);
      if (file == null) return; // Cancelado.

      // El tamaño se mira antes de leer: un PDF puede pesar cientos de MB y
      // cargarlo entero en memoria cerraría la app.
      final error = validateUpload(file.name, await file.length());
      if (error != null) {
        _showMessage(error);
        return;
      }
      name = file.name;
      bytes = await file.readAsBytes();
    } on Exception {
      // Cámara denegada, archivo que ya no existe, plugin sin instalar... Cada
      // caso lanza un tipo distinto, y para el cliente el mensaje es el mismo.
      _showMessage(switch (source) {
        UploadSource.camera => 'No se ha podido abrir la cámara',
        UploadSource.gallery => 'No se ha podido abrir la foto',
        UploadSource.pdf => 'No se ha podido abrir el PDF',
      });
      return;
    } finally {
      if (source == UploadSource.pdf) unawaited(_clearPickedCopies());
    }
    if (!mounted) return;
    // Sin await: la pantalla sigue la subida por el provider, no esperando aquí.
    context.read<UploadProvider>().upload(fileName: name, bytes: bytes);
  }

  /// Los dos selectores devuelven un [XFile], así que lo que viene después no
  /// tiene que saber de dónde sale el archivo.
  Future<XFile?> _pickFile(UploadSource source) async {
    switch (source) {
      case UploadSource.camera || UploadSource.gallery:
        // imageQuality y maxWidth reducen la foto de varios MB a unos cientos
        // de KB: la subida es más rápida y no choca con el límite de 10 MB.
        return _picker.pickImage(
          source: source == UploadSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          imageQuality: 75,
          maxWidth: 2000,
        );
      case UploadSource.pdf:
        final file = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
        return file?.xFile;
    }
  }

  /// file_picker copia el PDF elegido a la caché de la app. Una vez leído ya no
  /// hace falta, y es mejor no dejar facturas guardadas en el móvil.
  Future<void> _clearPickedCopies() async {
    try {
      await FilePicker.clearTemporaryFiles();
    } on Exception {
      // Android vacía la caché por su cuenta si hace falta espacio.
    }
  }

  void _showMessage(String text) {
    // Tras los await la pantalla podría haberse cerrado: sin esta comprobación
    // usaríamos un context que ya no sirve.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InvoicesProvider>();
    final upload = context.watch<UploadProvider>();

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
          if (upload.phase != UploadPhase.idle)
            _UploadBanner(
              phase: upload.phase,
              message: upload.message ?? '',
              onClose: upload.reset,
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
      floatingActionButton: FloatingActionButton(
        // Con onPressed null el FAB no se ve gris: el spinner deja claro que
        // hay una subida en marcha y por eso no responde.
        onPressed: upload.isBusy ? null : _pickInvoice,
        tooltip: 'Subir factura',
        child: upload.isBusy
            ? const _SmallSpinner(color: AppStyles.surfaceWhite)
            : const Icon(Icons.add),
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

/// Aviso bajo los chips con el estado de la subida. Lee del provider, así que
/// sigue ahí aunque se cambie de pestaña y se vuelva.
class _UploadBanner extends StatelessWidget {
  const _UploadBanner({
    required this.phase,
    required this.message,
    required this.onClose,
  });

  final UploadPhase phase;
  final String message;
  final VoidCallback onClose;

  /// Solo mientras se envía el archivo no se puede cerrar el aviso.
  bool get _isUploading => phase == UploadPhase.uploading;

  @override
  Widget build(BuildContext context) {
    final (Color background, Widget icon) = switch (phase) {
      UploadPhase.done => (
        AppStyles.successColor.withValues(alpha: 0.15),
        const Icon(Icons.check_circle_outline, color: AppStyles.successColor),
      ),
      UploadPhase.failed => (
        AppStyles.backgroundError,
        const Icon(Icons.error_outline, color: AppStyles.errorColor),
      ),
      // Esperando a FacturIA: reloj y no spinner, porque la app no está
      // trabajando, solo esperando su turno.
      UploadPhase.pending => (
        AppStyles.surfaceBlue,
        const Icon(Icons.schedule, color: AppStyles.primaryColor),
      ),
      // idle no llega aquí (la pantalla no dibuja el aviso); va con uploading
      // para que el switch cubra todos los casos.
      UploadPhase.uploading || UploadPhase.idle => (
        AppStyles.surfaceBlue,
        const _SmallSpinner(color: AppStyles.primaryColor),
      ),
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppStyles.spacing16,
        0,
        AppStyles.spacing16,
        AppStyles.spacing12,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppStyles.spacing12,
        vertical: AppStyles.spacing8,
      ),
      // Alto mínimo fijo: el aviso no salta de tamaño al aparecer la ✕.
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: AppStyles.spacing12),
          Expanded(child: Text(message, style: AppStyles.bodySmall)),
          if (!_isUploading)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Cerrar',
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

/// Indicador de carga pequeño, del tamaño de un icono.
class _SmallSpinner extends StatelessWidget {
  const _SmallSpinner({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}
