# Plan de la app Flutter — Portal Cliente (MVP)

**Fecha:** 26/11/2026 · **Entrega del curso:** 16/12/2026
**Alcance:** pantallas A01 a A05. El chat (A06) y las notificaciones push quedan fuera.
**Alta de usuarios:** solo por invitación. La gestoría crea el usuario en Firebase, el cliente pone la contraseña con el enlace del correo y activa la cuenta con el código de invitación.
**Contrato de la API:** `docs/API_CONTRACT.md` (manda sobre este plan si hay diferencias).

Cómo usar este documento: cada fase tiene tareas con casilla, lo que se aprende de Flutter y un criterio de "hecho". Sigue el orden: cada fase se apoya en la anterior. Las tareas marcadas con **(opcional)** se pueden recortar si falta tiempo.

---

## 1. Dónde estamos

| Parte                                                       | Estado                                     |
| ----------------------------------------------------------- | ------------------------------------------ |
| Sistema de diseño (`lib/styles/app_styles.dart`)            | Hecho                                      |
| Splash, login, activar cuenta / recuperar contraseña        | Hecho (solo Firebase, sin llamar a la API) |
| Navegación inferior con 3 pestañas (`home_screen.dart`)     | Hecho                                      |
| App bar común y avatar con iniciales                        | Hecho                                      |
| Cerrar sesión con confirmación                              | Hecho                                      |
| Modelos Dart del contrato (`lib/models/`)                   | Hecho (sin `aeatStatus`)                   |
| Capa de red (`services/`) y repositories                    | **Nada**                                   |
| Gestión de estado                                           | **Nada** (solo `setState`)                 |
| Inicio (A02), Documentos (A03), Detalle (A04), Perfil (A05) | **Esqueletos vacíos**                      |
| Código de invitación (`registerClient`)                     | **No existe pantalla**                     |
| Subida de facturas                                          | **Nada**                                   |
| Tests                                                       | **Nada** (no hay carpeta `test/`)          |

---

## 2. Decisiones de arquitectura

- **Estado:** `provider` con `ChangeNotifier`. Un provider por área (sesión, facturas, dashboard, subida).
- **Red:** paquete `http`. Un `ApiClient` compartido (`lib/services/`) que sabe hablar con Apps Script (envoltorio, redirección 302, errores). Los repositorios lo usan; las pantallas y los providers no lo ven.
- **Capas:** pantalla → provider → repository (clase abstracta) → `ApiClient`. Las pantallas nunca llaman a `http` ni a `FirebaseAuth` directamente.
- **Token:** `getIdToken()` normal en cada llamada (Firebase lo renueva solo al caducar) y `getIdToken(true)` solo al reintentar tras `AUTH_INVALID` / `AUTH_EXPIRED`. Forzar la renovación en todas las llamadas añade una petición extra cada vez.
- **Sesión:** Firebase ya guarda la sesión en el móvil. No hace falta `flutter_secure_storage` en el MVP: el token no se guarda en ningún sitio.
- **URL de la API:** fuera del repositorio, con `--dart-define-from-file` (archivo en `.gitignore`, igual que `firebase_options.dart`).

### Patrón repository: qué hace cada capa

Es el patrón de las diapositivas del curso ("10B - Patró Repositori") y del ejemplo del tutor (`RecipeRepository`, `ApiRecipeRepository`, `FirebaseRecipeRepository`). La idea: la pantalla y el provider solo conocen una **clase abstracta** (el "enchufe") que dice _qué se puede pedir_. Una clase concreta dice _cómo se hace_. Si cambia la API, se cambia la implementación y no la app.

|                       | **Repository** (`lib/repositories/`)                                                                                                       | **Provider** (`lib/providers/`)                                                          |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------- |
| Pregunta que responde | _¿Qué datos puede pedir la app?_                                                                                                           | _¿Qué está viendo ahora la pantalla?_                                                    |
| Qué hace              | Un método por cosa que necesita la app, que devuelve modelos Dart. La abstracta lo declara; `Api…Repository` lo implementa con `ApiClient` | Guarda el estado de la interfaz: cargando, lista, filtro, error                          |
| Guarda estado         | No. Recibe parámetros y devuelve un `Future`                                                                                               | Sí. Variables que cambian con el tiempo                                                  |
| Avisa a la UI         | No sabe que la UI existe                                                                                                                   | Llama a `notifyListeners()` y los widgets se repintan                                    |
| Importa Flutter       | No (Dart puro): fácil de testear                                                                                                           | Sí (`ChangeNotifier`)                                                                    |
| Ejemplo               | `InvoiceRepository.getInvoices(tipo: 'RECIBIDAS', page: 2)`                                                                                | `InvoicesProvider` con `items`, `isLoading`, `error`, `selectedFilter`, `loadNextPage()` |

Una analogía: el repository es el repartidor que trae el pedido (y da igual en qué moto venga); el provider es la mesa donde se sirve, que sabe qué hay encima y avisa cuando cambia.

**Y `ApiClient`?** Es la pieza de bajo nivel que comparten todos los repositorios: monta la petición, sigue el 302, pone el token y traduce los errores. En el ejemplo del tutor esa lógica está dentro de cada repository (`getBody`). Aquí hay varios repositorios y no queremos repetirla en todos. Ni la pantalla ni el provider la usan.

**Qué se gana (y por qué merece la pena aquí):**

- Cambiar de implementación toca una sola línea, en `main()`. Por ejemplo, para Flutter Web habrá que pasar por un proxy: bastaría con crear otra clase que implemente el mismo repository.
- En los tests, el provider recibe un repository falso, sin red ni Firebase.
- Firebase queda detrás de un repository igual que la API (`AuthRepository` y `FirebaseAuthRepository`, Fase 2), como hace el tutor con `FirebaseRecipeRepository`.

El flujo de una acción, por ejemplo cambiar el chip a "Recibidas":

```
Pantalla ──(1) context.read<InvoicesProvider>().setFilter(RECIBIDAS)
   ▲
   │                    InvoicesProvider
   │                    (2) isLoading = true; notifyListeners()
   │                    (3) await _repository.getInvoices(...) ──▶ InvoiceRepository (abstracta)
   │                                                               └▶ ApiInvoiceRepository
   │                                                                   └▶ ApiClient ──▶ Apps Script
   │                    (4) items = resultado; isLoading = false
   └──(5) notifyListeners() → la pantalla se repinta con context.watch
```

Esqueleto para ver la forma (no es la implementación):

```dart
// repositories/invoice_repository.dart: el "enchufe", solo dice qué se puede pedir.
abstract class InvoiceRepository {
  Future<InvoicePage> getInvoices({required String tipo, int page = 1});
}

// repositories/api_invoice_repository.dart: cómo se hace, con la API de Apps Script.
class ApiInvoiceRepository extends InvoiceRepository {
  ApiInvoiceRepository(this._client);
  final ApiClient _client;

  @override
  Future<InvoicePage> getInvoices({required String tipo, int page = 1}) { ... }
}

// providers/invoices_provider.dart: solo conoce el tipo abstracto.
class InvoicesProvider extends ChangeNotifier {
  InvoicesProvider(this._repository);
  final InvoiceRepository _repository;

  List<InvoiceSummary> items = [];
  bool isLoading = false;
  ApiException? error;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    try {
      items = (await _repository.getInvoices(tipo: 'TODAS')).items;
      error = null;
    } on ApiException catch (e) {
      error = e;
    }
    isLoading = false;
    notifyListeners();
  }
}

// main.dart: el único sitio donde se elige la implementación.
final InvoiceRepository invoiceRepository = ApiInvoiceRepository(apiClient);
```

Repositorios del proyecto (pocos, para no alargar el trabajo):

| Repository                | Implementación           | Métodos                                                                           |
| ------------------------- | ------------------------ | --------------------------------------------------------------------------------- |
| `AuthRepository` (Fase 2) | `FirebaseAuthRepository` | login, logout, enlace de contraseña, token                                        |
| `ProfileRepository`       | `ApiProfileRepository`   | `getProfile`, `registerClient`                                                    |
| `InvoiceRepository`       | `ApiInvoiceRepository`   | `getInvoices`, `getInvoice`, `getInvoiceFile`, `uploadInvoice`, `getUploadStatus` |
| `DashboardRepository`     | `ApiDashboardRepository` | `getDashboard`                                                                    |

`ping` no es de ningún repository: solo sirve para probar la conexión. Se llama directamente a `ApiClient` en la prueba de la Fase 1.

Reglas para no mezclar las capas:

- Una pantalla nunca llama a un repository directamente: siempre pasa por su provider.
- Un repository nunca llama a `notifyListeners()` ni recibe un `BuildContext`.
- Provider y pantallas dependen del tipo **abstracto** (`InvoiceRepository`), nunca de `ApiInvoiceRepository`.
- Si una pantalla tiene un estado muy local (por ejemplo, la casilla de "mostrar contraseña"), basta con `setState`. No todo necesita provider.
- Los repositorios se crean una vez en `main()` y se pasan a los providers por el constructor.

### Estructura de carpetas objetivo

```
lib/
├── config/      api_config.dart
├── models/      (existentes) + dashboard_model.dart
├── services/    api_client.dart, api_exception.dart
├── repositories/ auth_repository.dart + firebase_auth_repository.dart,
│                profile_repository.dart + api_profile_repository.dart,
│                invoice_repository.dart + api_invoice_repository.dart,
│                dashboard_repository.dart + api_dashboard_repository.dart
├── providers/   session_provider.dart, invoices_provider.dart,
│                dashboard_provider.dart, upload_provider.dart
├── screens/     (existentes) + invite_code_screen.dart, account_blocked_screen.dart
├── widgets/     invoice_card.dart, status_badge.dart, state_views.dart (carga/error/vacío)
├── utils/       formatters.dart
└── styles/      app_styles.dart
```

### Paquetes a añadir

| Paquete                          | Para qué                                          | Fase |
| -------------------------------- | ------------------------------------------------- | ---- |
| `http`                           | Llamadas a la API                                 | 1    |
| `provider`                       | Gestión de estado                                 | 2    |
| `intl` + `flutter_localizations` | Importes en euros y fechas en español             | 3    |
| `url_launcher`                   | Abrir el correo del gestor                        | 3    |
| `image_picker`                   | Cámara y galería (ya comprime con `imageQuality`) | 6    |
| `file_picker`                    | Elegir un PDF                                     | 6    |
| `path_provider` + `open_filex`   | Guardar y abrir el PDF descargado                 | 5    |

`firebase_ui_auth` está en `pubspec.yaml` pero no se usa en `lib/`: comprobar y quitar.

---

## 3. Cambios de diseño respecto al Figma

El Figma muestra datos que la API no da. Lo que cambia:

| Pantalla       | En el Figma                                          | En el MVP                                                                                                                                                                                                                                                     |
| -------------- | ---------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A01 Login      | Pie "Cumplimiento RGPD & Veri\*factu"                | Quitar la mención a Veri\*factu                                                                                                                                                                                                                               |
| A02 Inicio     | "Deducción estimada 71 % optimizado"                 | Tarjeta de IVA: mostrar repercutido, soportado y saldo (`outputVat`, `deductibleVat`, `vatBalance`) tal como llegan de getDashboard, presentados como estimación. Destacar las facturas pendientes (`provisional.invoiceCount`) para animar a subir el resto. |
| A02 Inicio     | Insignia "+12 %" en gastos                           | Quitar: no hay dato de comparación                                                                                                                                                                                                                            |
| A02 Inicio     | "¿Tienes dudas? Consultar" (chat)                    | Enlace al correo del gestor (`managerEmail`) o quitar                                                                                                                                                                                                         |
| A02 Inicio     | Cifras únicas                                        | Dos bloques: confirmado (`confirmed`) y pendiente de revisión (`provisional`)                                                                                                                                                                                 |
| A03 Documentos | Conmutador Gastos/Ingresos **y** chips               | Solo chips: Todas, Emitidas, Recibidas, Tickets                                                                                                                                                                                                               |
| A03 Documentos | Chip "Rectificativas"                                | Quitar: la API no tiene ese tipo                                                                                                                                                                                                                              |
| A03 Documentos | Categoría ("Software & SaaS")                        | Quitar: no viene en la API                                                                                                                                                                                                                                    |
| A04 Detalle    | Bloque Veri\*factu, QR y huella                      | Quitar                                                                                                                                                                                                                                                        |
| A04 Detalle    | Jurisdicción fiscal, concepto/categoría, tipo de IVA | Quitar. El tipo de IVA se puede calcular como `vat / base` **(opcional)**                                                                                                                                                                                     |
| A04 Detalle    | Botón "Subir factura"                                | Quitar de aquí: la subida va en Inicio y en el botón + de Documentos                                                                                                                                                                                          |
| A04 Detalle    | Diseño completo (cabecera, revisión, desglose, PDF)  | **Recortado (9/12):** esqueleto con nombre e importe de la contraparte. Ver nota en la Fase 5 |
| A05 Perfil     | "Conexión AEAT activa · Sincronizado hoy"            | Insignia con `client.status` (Activo / Semiactivo)                                                                                                                                                                                                            |
| A05 Perfil     | Epígrafe IAE, plan de asesoría                       | Quitar: no vienen en la API                                                                                                                                                                                                                                   |
| A05 Perfil     | Notificaciones, Facturación Veri\*factu              | Quitar. Queda "Cambiar contraseña" y una tarjeta "Tu gestor"                                                                                                                                                                                                  |
| Todas          | Campana de notificaciones                            | Ocultar: no hay backend                                                                                                                                                                                                                                       |
| Navegación     | 4 pestañas con Consultas                             | 3 pestañas (ya está así)                                                                                                                                                                                                                                      |

---

## 4. Calendario hasta la entrega

Hay 20 días de calendario y el trabajo estimado es de 13 a 17 días, así que va justo: no hay margen para retrasarse más de un par de días sin recortar (ver §6). Fines de semana y festivos (6 y 8 de diciembre) cuentan como días de trabajo; si alguno no lo es, adelanta el recorte.

| Fechas                 | Fase           | Hito para seguir en plazo                                            |
| ---------------------- | -------------- | -------------------------------------------------------------------- |
| Jue 26 – Vie 27 nov    | 0 y 1 (inicio) | Proyecto limpio, `ApiClient` escrito                                 |
| Sáb 28 – Dom 29 nov    | 1              | **`ping` funciona desde el móvil** (si no, todo lo demás se bloquea) |
| Lun 30 nov – Mié 2 dic | 2              | Login → invitación → Home con perfil real                            |
| Jue 3 dic              | 3              | Perfil A05 con datos reales                                          |
| Vie 4 – Dom 6 dic      | 4              | Listado A03 con filtros y paginación                                 |
| Lun 7 – Mar 8 dic      | 5              | Detalle A04 y ver PDF                                                |
| Mié 9 – Vie 11 dic     | 6              | **Subida con foto hasta ver el estado final**                        |
| Sáb 12 – Dom 13 dic    | 7              | Dashboard A02                                                        |
| Lun 14 – Mar 15 dic    | 8              | Pruebas en dispositivo, APK, README, capturas                        |
| **Mié 16 dic**         | Entrega        | —                                                                    |

Puntos de control: si el **2 de diciembre** la Fase 2 no está cerrada, recorta ya los dos primeros niveles de §6. Si el **11 de diciembre** la subida no funciona, entrega sin "Última actividad" en Inicio y sin PDF en la subida.

---

## 5. Fases

Las estimaciones son orientativas.

### Fase 0 — Puesta al día (0,5 día)

Dejar el proyecto coherente con el contrato actual antes de construir encima.

- [x] Quitar `AeatStatus` y el campo `aeatStatus` de `lib/models/user_model.dart` (cambio de contrato del 26/11).
- [x] Actualizar `agent.md`: quitar `AeatStatus`, corregir la lista de endpoints (todos son `POST` con el token en el cuerpo, no `GET ?userUid=`), y la estructura de carpetas.
- [x] La fuente Sarabun está en `AppStyles.fontFamily` pero no está declarada en `pubspec.yaml`, así que hoy se ve la fuente por defecto. Añadir los `.ttf` a `assets/fonts/` y la sección `fonts:`.
- [x] `lib/main.dart`: el prefijo de `debugPrint` es `[Receptari]` (de otro proyecto). Cambiarlo.
- [x] Quitar "Veri\*factu" del pie de `lib/widgets/auth_layout.dart`.
- [x] Renombrar a inglés las variables en castellano de `login_screen.dart`, `activate_account_screen.dart` y `user_avatar.dart` (`_ocultarPassword`, `_mostrarMensaje`, `recuperarPassword`…), como pide `agent.md`. Incluye `destino` → `nextScreen` en `splash_screen.dart`.
- [x] Hacer commit de `docs/API_CONTRACT.md` y `auth_layout.dart`, que estaban modificados sin confirmar.

**Aprendizaje Flutter:** declarar fuentes y assets en `pubspec.yaml`; `flutter analyze`.
**Hecho cuando:** `flutter analyze` sin avisos y la app arranca con Sarabun.

### Fase 1 — Capa de red y `ping` (1,5 a 2 días)

Es la fase con más riesgo técnico: hazla antes que cualquier pantalla.

- [x] Añadir `http`. Crear `config/api_config.dart` que lea la URL con `String.fromEnvironment`. Crear el archivo de entorno, añadirlo a `.gitignore` y configurar el lanzamiento en `.vscode/launch.json`.
- [x] `services/api_exception.dart`: una excepción propia con `ApiErrorCode`, mensaje y `requestId`. Añadir casos para "sin conexión" y "tiempo agotado", que no vienen de la API. _(Sin `requestId` por ahora: opcional, se puede añadir cuando haga falta para soporte.)_
- [x] `services/api_client.dart`: un método `post(action, data, {auth})` que monta el envoltorio (`action`, `apiVersion: "1"`, `idToken`, `data`), envía, decodifica y devuelve `ApiResponse<T>` o lanza `ApiException`.
- [x] **Redirección 302.** Apps Script responde al `POST` con un 302 hacia `googleusercontent.com`, y el cliente HTTP de Dart no sigue redirecciones en `POST`. Hay que leer la cabecera `location` y hacer un `GET` a esa URL. Pruébalo con `ping` en un dispositivo real.
- [x] Timeout (30 s; las subidas necesitarán más) y captura de `SocketException` / `TimeoutException`.
- [x] Reintento único: ante `AUTH_INVALID` / `AUTH_EXPIRED`, pedir `getIdToken(true)` y repetir una vez. Ante `RATE_LIMITED`, no reintentar.
- [x] `repositories/profile_repository.dart` (clase abstracta con `getProfile()` y `registerClient()`) y `repositories/api_profile_repository.dart` (la implementa con `ApiClient`). Empieza solo por `getProfile()`. `ping` se prueba llamando directamente a `ApiClient`.
- [x] Android: añadir el permiso `INTERNET` en `android/app/src/main/AndroidManifest.xml` (en debug funciona sin él; en release no).
- [x] Tests unitarios: `fromJson` de los modelos y `ApiClient` con `MockClient` de `package:http/testing.dart` (respuesta correcta, `ok: false`, 302, sin red). _(Hechos: 17 tests en `test/`, con `ApiClient` y `ApiProfileRepository`. El mapeo de `PortalProfile` y `RegisterClientResult` se prueba a través del repository.)_

**Aprendizaje Flutter:** `Future` / `async` / `await`; `jsonEncode` / `jsonDecode`; genéricos (`ApiResponse<T>` con función `fromData`); clases abstractas, `extends` y `@override` (patrón repository); excepciones propias y `try` / `on` / `catch`; inyección de dependencias por constructor para poder testear; `--dart-define`; primeros tests con `flutter test`.
**Hecho cuando:** `ping` devuelve `pong: true` desde el móvil y los tests pasan.

### Fase 2 — Sesión y control de acceso (2 días)

Hoy el login lleva directo a `HomeScreen` sin preguntar a la API si la cuenta está activa.

- [x] Añadir `provider`. Mover `Firebase.initializeApp` de `splash_screen.dart` a `main()` y envolver la app en `ChangeNotifierProvider` (pasará a `MultiProvider` cuando haya un segundo provider, en la Fase 4).
- [x] `repositories/auth_repository.dart` (abstracta) y `repositories/firebase_auth_repository.dart`: envolver `FirebaseAuth` (login, logout, enlace de contraseña, token). Las pantallas dejan de importar `firebase_auth`.
- [x] `providers/session_provider.dart` con un estado claro: `loading`, `signedOut`, `pendingInvite`, `active` (con `PortalProfile`), `blocked`, `error`.
- [x] Lógica al arrancar y tras el login: si hay usuario verificado → `getProfile` →
  - correcto → Home;
  - `ACCOUNT_PENDING` → pantalla de código de invitación;
  - `ACCOUNT_DISABLED` / `FORBIDDEN` → pantalla de cuenta bloqueada con botón de cerrar sesión;
  - sin red → pantalla de error con "Reintentar".
- [x] Sustituir los `Navigator.pushReplacement` de splash, login y logout por un widget raíz que elija pantalla según el estado de la sesión.
- [x] `screens/invite_code_screen.dart`: campo del código, llamada a `registerClient`, mensajes para `FORBIDDEN` (código inválido, caducado o usado) y `RATE_LIMITED`. Reutiliza `AuthLayout`, `AuthField` y `AuthSubmitButton`.
- [ ] Correo sin verificar: hoy el login cierra la sesión y muestra un aviso. Añadir "Reenviar correo de verificación" **(opcional)**.
- [x] `splash_screen.dart`: quitar la espera fija de 2 s y el `setState` posterior a la navegación.
- [x] `PortalAppBar` y `ClientProfileScreen` leen el usuario del provider, no de `FirebaseAuth.instance`. Al tocar el avatar se va a la pestaña Perfil.
- [x] Probar el flujo completo con `portalCreateTestInvitation()` (ver §10 del contrato).

**Aprendizaje Flutter:** `ChangeNotifier`, `notifyListeners`, `context.watch` / `context.read` / `Consumer`; por qué subir el estado por encima de las pantallas; navegación declarativa según estado frente a `Navigator.push` imperativo; `enum` con `switch` exhaustivo; ciclo de vida y `mounted`.
**Hecho cuando:** una cuenta nueva pasa por invitación y entra; una bloqueada no ve datos; al reabrir la app se entra sin volver a hacer login.

### Fase 3 — Perfil, A05 (1 día)

La pantalla con datos más sencilla: el perfil ya está cargado en la sesión.

- [x] Añadir `intl` y `flutter_localizations`; configurar `locale` español en `MaterialApp`. Crear `utils/formatters.dart` (importes `1.452,00 €`, fechas `24 mar 2026`).
- [x] Tarjeta de empresa: avatar con iniciales, `client.name`, `client.nif`, `client.address`.
- [x] `widgets/status_badge.dart`: insignia reutilizable (texto + color). Usarla para `client.status`.
- [x] Tarjeta "Tu gestor" con `managerEmail` y botón que abre el correo (`url_launcher`).
- [x] Fila "Cambiar contraseña": envía el enlace con el método que ya existe y muestra confirmación.
- [x] Datos de cuenta: correo, miembro desde, último acceso.
- [x] Mantener el botón de cerrar sesión; convertir la pantalla en desplazable.
- [ ] Versión de la app en el pie **(opcional)**.

**Aprendizaje Flutter:** composición de widgets y extracción de componentes; `ListTile`, `Card`, `SingleChildScrollView`; formateo con `intl`; localización; abrir apps externas.
**Hecho cuando:** A05 muestra datos reales del cliente de prueba y no desborda en pantallas pequeñas.

### Fase 4 — Listado de documentos, A03 (2 a 3 días)

- [x] `InvoiceRepository.getInvoices(...)` (y su implementación `ApiInvoiceRepository`) con `tipo`, `search`, `page`, `pageSize`, y fechas.
- [x] `providers/invoices_provider.dart`: lista, filtro actual, texto de búsqueda, página, `total`, y estados de carga inicial, carga de más, error y vacío.
- [x] `widgets/invoice_card.dart`: nombre y NIF de la contraparte, fecha, importe total e insignia de estado. Se reutiliza en Inicio.
- [x] Textos de estado para el cliente: `revisado` → "Revisada"; `ok` → "Procesada, pendiente de revisión"; `revisionNeeded` → "En revisión"; `noFactura` → "No es factura". Confirmar los textos con la gestoría.
- [x] Chips de filtro (Todas, Emitidas, Recibidas, Tickets). Al cambiar, se reinicia la paginación.
- [x] Buscador con espera de 400 ms antes de llamar (`Timer`), para no gastar el límite de 120 peticiones por minuto.
- [x] Scroll infinito: `ListView.builder` + `ScrollController`; pedir la página siguiente cerca del final mientras `items.length < total`.
- [x] `RefreshIndicator` para recargar tirando hacia abajo.
- [x] `widgets/state_views.dart`: vistas de carga, error con "Reintentar" y lista vacía. Se usan en todas las pantallas.
- [x] Contador "18 documentos" con `total`.
- [ ] Filtro por fechas con `showDateRangePicker` **(opcional)**.
- [x] Botón flotante + (se conecta en la Fase 6).
- [x] Al tocar una tarjeta, navegar al detalle pasando el `id`.
- [ ] Test de widget de `InvoiceCard`.

**Aprendizaje Flutter:** `ListView.builder` y por qué es perezoso; `ScrollController` y `dispose`; paginación; `RefreshIndicator`; debounce con `Timer`; `ChoiceChip`; estados de carga, error y vacío; `IndexedStack` y por qué las pestañas conservan su estado; tests de widget.
**Hecho cuando:** se ven las facturas reales, filtrar y buscar funciona, y con más de 20 facturas carga la segunda página.

### Fase 5 — Detalle de factura, A04 (1,5 a 2 días)

> **Recortada el 9/12/2026 (decidido con el tutor):** por falta de tiempo, el detalle se queda como esqueleto. `InvoiceDetailScreen` recibe el `InvoiceSummary` del listado y muestra el nombre de la contraparte y el importe, lo justo para comprobar la navegación. Las tareas de abajo quedan pendientes y no entran en el MVP; si sobra tiempo al final, el orden para retomarlas es: datos y desglose, bloque de revisión, y por último el PDF.
>
> **Retomada el 28/12/2026, después de la entrega:** hechos los datos, el desglose, la revisión y ver el documento. Probado en el A50.

- [x] Modelo `InvoiceDetail` (los campos de `InvoiceSummary` más `reviewedBy` y `reviewedAt`) y `InvoiceRepository.getInvoice(id)`.
- [x] `InvoiceDetailScreen` recibe el `id` y, si viene del listado, el resumen para pintar al instante mientras carga el detalle.
- [x] Cabecera: tipo, número, importe total destacado.
- [x] Bloque de revisión: estado, revisado por y fecha.
- [x] Bloque de contraparte: "Proveedor" si es recibida o ticket, "Cliente" si es emitida.
- [x] Desglose: fecha, base imponible, cuota de IVA, retención de IRPF y total. Mostrar la divisa si no es EUR.
- [x] `NOT_FOUND`: mensaje "Factura no disponible" y volver.
- [x] Ver el documento (si `hasPdf`): `getInvoiceFile` → `base64Decode` → guardar en la carpeta temporal → abrir con `open_filex`. Las imágenes se pueden mostrar con `Image.memory`. Indicador de carga: esta llamada es lenta.
- [ ] Botón compartir **(opcional)**.

**Aprendizaje Flutter:** paso de argumentos entre pantallas; `FutureBuilder` frente a provider para estado local de una pantalla; `Uint8List` y Base64; sistema de archivos con `path_provider`; app bar con botón atrás.
**Hecho cuando:** desde el listado se abre el detalle con datos reales y se puede ver el PDF.

### Fase 6 — Subida de facturas (2 a 3 días)

- [x] Añadir `image_picker` y `file_picker` (`file_picker` queda con la subida de PDF, ver §9). Permisos: `NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription` en `ios/Runner/Info.plist` **(iOS queda para después de la entrega, ver §9: la entrega es un APK de Android)**.
- [x] Hoja inferior con tres opciones: hacer foto, elegir de la galería, elegir PDF (de momento solo las dos primeras; el PDF queda para §9).
- [x] Comprimir las fotos al capturarlas (`imageQuality` ~75 y `maxWidth` ~2000).
- [x] Validar antes de enviar: tipo (PDF, JPEG, PNG) y tamaño máximo de 10 MB (de momento JPEG y PNG).
- [x] Codificar a Base64 fuera del hilo principal con `compute`, para que la interfaz no se congele.
- [x] `InvoiceRepository.uploadInvoice(...)` con timeout más largo (90 s) e indicador de progreso.
- [x] Errores con mensaje propio: `DUPLICATE`, `FILE_TOO_LARGE`, `UNSUPPORTED_MEDIA_TYPE`, `CLIENT_FOLDER_NOT_READY`.
- [x] `providers/upload_provider.dart`: tras subir, consultar `getUploadStatus` cada 3 s (de momento cada 10 s, porque el procesado en FacturIA aún es manual; ver §9). Parar en `PROCESADO`, `ERROR`, `DUPLICADO` y también en `REVISION` (para el cliente es final hasta que la gestoría revise).
- [x] Límite de espera: el pipeline puede tardar hasta 5 minutos. Tras unos 2 minutos (de momento 5), dejar de consultar y mostrar "Seguimos procesándola; la verás en Documentos". No bloquear la app mientras tanto.
- [x] Cancelar el temporizador en `dispose`.
- [x] Al terminar, recargar el listado y el dashboard (el listado ya; el dashboard se añade al `onFinished` de `main.dart` en la Fase 7).
- [x] Conectar el botón + de Documentos.

**Aprendizaje Flutter:** plugins nativos y permisos por plataforma; `showModalBottomSheet`; `dart:io` `File` y bytes; isolates con `compute`; `Timer.periodic` y su cancelación; comunicación entre providers; probar en dispositivo real (la cámara no va en el simulador de iOS).
**Hecho cuando:** una foto hecha con el móvil aparece en la hoja `FACTURAS` y la app muestra su estado final.

### Fase 7 — Inicio / dashboard, A02 (1,5 a 2 días)

Va al final porque reutiliza la tarjeta de factura y la subida.

- [x] `models/dashboard_model.dart`: `DashboardPeriod`, `DashboardTotals` y `Dashboard`, según §5.6 del contrato (no vienen hechos).
- [x] `DashboardRepository.getDashboard()` (y `ApiDashboardRepository`) y `providers/dashboard_provider.dart`.
- [x] Saludo con `client.name` y chip con `period.quarterLabel`.
- [x] Tarjeta de IVA: repercutido, soportado y saldo, con texto "a ingresar" o "a compensar" según el signo. Aviso "Cálculo orientativo".
- [x] Tarjeta de cierre: `daysToClose`, `filingDeadline` y `daysToDeadline`.
- [x] Dos tarjetas pequeñas: facturas del trimestre (confirmadas y pendientes) y gastos.
- [x] Distinguir visualmente `confirmed` de `provisional` ("pendiente de revisión").
- [x] Si `nonEurCount > 0`, avisar de que hay facturas en otra divisa sin sumar.
- ~~Tarjeta "Subida de documentos" con los botones de la Fase 6.~~ Recortada: la subida está en Documentos (botón +). Pasa al §9.
- ~~"Última actividad": las 5 facturas más recientes con `InvoiceCard`.~~ Recortada por tiempo. Pasa al §9.
- [x] `RefreshIndicator` y estados de carga y error.
- [ ] Renombrar `main_screen.dart` a `dashboard_screen.dart` y la etiqueta "Home" a "Inicio" **(opcional)**.

**Aprendizaje Flutter:** `Row` / `Expanded` / `Flexible` y diseño en rejilla; `LinearProgressIndicator`; `Future.wait` para llamadas en paralelo; cambiar de pestaña desde una pantalla hija (callback o provider de navegación).
**Hecho cuando:** las cifras de `confirmed` coinciden con el libro registro del cliente de prueba.

### Fase 8 — Pulido, pruebas y entrega (1,5 a 2 días)

- [ ] Repasar cada pantalla en los cuatro estados: cargando, con datos, vacía y con error.
- [ ] Probar sin conexión (modo avión) en cada pantalla.
- [ ] Probar en pantalla pequeña y con el tamaño de letra del sistema ampliado.
- [ ] Probar en el A50 (Android): login, invitación, listado, subida con cámara, Inicio y perfil. iOS, detalle y PDF quedan fuera de la entrega (§9).
- [ ] Revisar que no se imprimen tokens ni Base64 en los logs.
- [x] Al cerrar sesión, vaciar `InvoicesProvider` y `DashboardProvider`: si entra otro cliente, no debe ver los datos del anterior ni un momento. _(Hecho: `clear()` en los tres providers, también `UploadProvider`; `SessionProvider.onSignedOut` los llama desde `main.dart`. Las respuestas que llegan tarde se descartan.)_
- [x] Icono y nombre de la app **(opcional)**. _(Hecho el 11/12/2026: `flutter_launcher_icons` y "Portal Cliente".)_
- [ ] `README.md`: qué es, cómo configurar Firebase (`flutterfire configure`), cómo pasar la URL de la API y cómo ejecutar.
- [ ] `flutter analyze` y `flutter test` limpios.
- [ ] Generar el APK de release y probarlo instalado (aquí salen los fallos de permisos).
- [ ] Capturas de pantalla para la entrega del curso.

**Aprendizaje Flutter:** modos debug y release; `flutter build apk`; accesibilidad básica (`Semantics`, `textScaler`); documentación de un proyecto.

---

## 6. Si falta tiempo: qué recortar

Orden de recorte, de lo primero que cae a lo último:

1. Todo lo marcado como **(opcional)**.
2. Filtro por fechas y compartir.
3. "Última actividad" en Inicio (dejar solo las tarjetas de cifras).
4. Subida de PDF (dejar solo cámara y galería).
5. Ver el PDF en el detalle (dejar solo los datos).

No recortables para que el MVP tenga sentido: Fases 0, 1, 2, el listado, el detalle con datos y la subida con foto.

---

## 7. Riesgos

| Riesgo                                                            | Qué hacer                                                                                                                                                          |
| ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| El 302 de Apps Script rompe los `POST`                            | Resolverlo en la Fase 1 con `ping`, antes de cualquier pantalla                                                                                                    |
| Cada llamada a Apps Script tarda 1 a 3 s                          | Guardar perfil y dashboard en los providers; pintar lo que ya se tiene mientras se recarga                                                                         |
| El pipeline tarda hasta 5 min en procesar                         | Límite de espera en el polling y mensaje claro (Fase 6); pedir que el trigger se baje a 1 min para la demo                                                         |
| Subidas grandes agotan el tiempo                                  | Comprimir fotos, validar tamaño antes de enviar, timeout largo                                                                                                     |
| 120 peticiones por minuto                                         | Debounce en la búsqueda, polling cada 3 s, sin reintentos en bucle                                                                                                 |
| El dashboard es una estimación                                    | El contrato lo da por validado para el MVP: la app muestra las cifras tal como llegan, como "orientativas", sin calcular nada ni inventar una "deducción estimada" |
| Plazo justo (20 días para 13 a 17 de trabajo)                     | Puntos de control del 2 y el 11 de diciembre (§4) y orden de recorte (§6)                                                                                          |
| El usuario de prueba no existe en Firebase o la invitación caduca | Preparar el cliente de prueba (usuario Firebase + `portalCreateTestInvitation()`) en la Fase 2 y tener uno de reserva para la demo                                 |

---

## 8. Pendiente de decidir

- Textos de los estados de factura que ve el cliente (confirmar con la gestoría).
- Antes de usar la app con clientes reales: que Daniel confirme la fórmula del dashboard y los plazos (§12 del plan de la API). Para el MVP del curso no bloquea.

---

## 9. Después de la entrega

La entrega del curso es un APK de Android, probado en un Samsung A50. Lo que queda fuera de ese alcance y habrá que hacer si la app sigue adelante:

- **iOS:** añadir los permisos de la cámara y de la fototeca en `ios/Runner/Info.plist` (`NSCameraUsageDescription` y `NSPhotoLibraryUsageDescription`, con un texto que explique para qué se usan). Sin ellos, la app se cierra al abrir la cámara. Probar login, invitación, listado y subida con cámara en un iPhone real (la cámara no funciona en el simulador de iOS) y generar el build de iOS.
- **Detalle de factura (A04):** hecho el 28/12/2026 (datos, desglose, revisión y ver el documento). Queda compartir, que es opcional.
- **Subida de PDF** (`file_picker`): hecha el 28/12/2026 y probada en el A50.
- **Varias subidas a la vez:** hoy el `UploadProvider` sigue una sola subida; si se sube otra mientras la anterior está pendiente, deja de seguir la anterior (no se pierde: está en INBOX y sale en Documentos). Pasar a una lista de subidas pendientes con un aviso tipo "2 facturas pendientes de procesar".
- **Procesado automático en FacturIA:** hoy se lanza a mano, por eso la app pregunta cada 10 s durante 5 minutos y luego deja de esperar. Cuando sea automático, volver a consultar cada 3 s (`pollInterval` y `maxPolls` en `main.dart`).
- **Dashboard: subida de documentos:** tarjeta en Inicio con los botones de cámara y galería de la Fase 6 (hoy solo está el + de Documentos).
- **Dashboard: última actividad:** las 5 facturas más recientes (`getInvoices` con `pageSize: 5`) con `InvoiceCard`, y "Ver todas" que cambia a la pestaña Documentos.
