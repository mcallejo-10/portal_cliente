# Portal Cliente

App móvil en Flutter para los clientes de una asesoría. El cliente consulta sus facturas, sube fotos de tickets y facturas, y ve un resumen orientativo del IVA del trimestre.

Es el proyecto final del curso de Flutter. La entrega es un APK de Android, probado en un Samsung Galaxy A50.

## Funcionalidades

- **Alta solo por invitación.** La asesoría da de alta al cliente en Firebase. El cliente pone su contraseña desde el enlace del correo y activa la cuenta con un código de invitación.
- **Inicio de sesión** con correo y contraseña (Firebase Authentication) y recuperación de contraseña.
- **Control de acceso:** si la cuenta está bloqueada o no está activada, la app muestra la pantalla correspondiente.
- **Inicio (dashboard):** trimestre en curso, IVA repercutido, soportado y saldo (orientativo), días para el cierre y el plazo de presentación, y número de facturas y gastos. Se distingue lo confirmado de lo que está pendiente de revisión.
- **Documentos:** listado paginado de facturas con filtro por tipo (Todas, Emitidas, Recibidas, Tickets) y recarga deslizando hacia abajo.
- **Detalle de factura:** importe total, estado de la revisión, cliente o proveedor y desglose (base, IVA, retención de IRPF). El documento original se puede ver: las fotos, dentro de la app; el PDF, con el visor del móvil.
- **Subida de facturas:** con la cámara, desde la galería o en PDF. Antes de enviar, se comprimen las fotos y se comprueban el tipo y el tamaño. Después, la app consulta el estado del procesado hasta que termina.
- **Perfil:** datos del cliente, contacto con el gestor por correo, cambio de contraseña y cierre de sesión.

## Arquitectura

```
Pantalla → Provider → Repository (clase abstracta) → ApiClient → API
```

- **Estado:** `provider` con `ChangeNotifier`, un provider por área: sesión, facturas, dashboard y subida.
- **Patrón repositorio:** las pantallas y los providers solo conocen las clases abstractas. Las implementaciones (`Api…Repository`, `FirebaseAuthRepository`) se crean en `main.dart`.
- **Red:** un único `ApiClient` (paquete `http`). Añade el token de Firebase, sigue la redirección de Apps Script y traduce los errores de la API a excepciones propias.
- **Backend:** una API en Google Apps Script, que no forma parte de este repositorio. El contrato está en [docs/API_CONTRACT.md](docs/API_CONTRACT.md).

```
lib/
├── config/        URL de la API (llega con --dart-define)
├── models/        Modelos Dart del contrato
├── providers/     Estado de la interfaz (ChangeNotifier)
├── repositories/  Clases abstractas e implementaciones (API y Firebase)
├── screens/       Pantallas
├── services/      ApiClient y excepciones
├── styles/        Sistema de diseño (colores, tipografía, espaciados)
├── utils/         Formato de fechas e importes, validación de la subida
└── widgets/       Componentes reutilizables
test/              Tests de modelos, repositorios y providers
docs/              Contrato de la API y plan de la app
```

## Requisitos

- Flutter 3.50.1 (Dart 3.13)
- Android Studio o un dispositivo Android con la depuración USB activada

## Configuración

Hay dos archivos que no están en el repositorio y que hay que crear antes de ejecutar la app.

### 1. Firebase: `lib/firebase_options.dart`

Lo genera FlutterFire CLI. Hace falta tener acceso al proyecto de Firebase:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

`android/app/google-services.json` y `ios/Runner/GoogleService-Info.plist` ya están en el repositorio.

### 2. URL de la API: `env/dev.json`

Copia el archivo de ejemplo y pon la URL del despliegue de Apps Script:

```bash
cp env/dev.example.json env/dev.json
```

```json
{
  "API_BASE_URL": "https://script.google.com/macros/s/…/exec"
}
```

Si no se pasa este archivo, la URL queda vacía y las llamadas a la API fallan.

## Ejecutar

```bash
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

En VS Code, la configuración **portal_cliente (dev)** de `.vscode/launch.json` ya pasa este archivo.

## Tests

```bash
flutter test
flutter analyze
```

Los tests cubren los modelos, el `ApiClient`, los repositorios y los providers. Usan un cliente HTTP y repositorios falsos, así que no necesitan red ni Firebase.

## Generar el APK

```bash
flutter build apk --debug --dart-define-from-file=env/dev.json
```

El APK queda en `build/app/outputs/flutter-apk/app-debug.apk`.

## Fuera del alcance de esta entrega

- Subida de varias facturas a la vez.
- iOS: faltan los permisos de cámara y galería en `Info.plist`.
- Chat con el gestor y notificaciones push.

El plan completo y su estado están en [docs/PLAN_APP_FLUTTER.md](docs/PLAN_APP_FLUTTER.md).
