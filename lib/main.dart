import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal_cliente/config/api_config.dart';
import 'package:portal_cliente/firebase_options.dart';
import 'package:portal_cliente/providers/dashboard_provider.dart';
import 'package:portal_cliente/providers/invoices_provider.dart';
import 'package:portal_cliente/providers/session_provider.dart';
import 'package:portal_cliente/providers/upload_provider.dart';
import 'package:portal_cliente/repositories/api_dashboard_repository.dart';
import 'package:portal_cliente/repositories/api_invoice_repository.dart';
import 'package:portal_cliente/repositories/api_profile_repository.dart';
import 'package:portal_cliente/repositories/firebase_auth_repository.dart';
import 'package:portal_cliente/repositories/invoice_repository.dart';
import 'package:portal_cliente/screens/auth_gate.dart';
import 'package:portal_cliente/services/api_client.dart';
import 'package:portal_cliente/services/document_opener.dart';
import 'package:portal_cliente/styles/app_styles.dart';
import 'package:provider/provider.dart';

void main() async {
  if (kReleaseMode) {
    debugPrint = (message, {wrapWidth}) => {};
  } else {
    debugPrint = (message, {wrapWidth}) {
      final lines = '$message'
          .split('\n')
          .map((line) => '[Portal-cliente] $line');
      debugPrintThrottled(lines.join('\n'), wrapWidth: wrapWidth);
    };
  }
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final authRepository = FirebaseAuthRepository(FirebaseAuth.instance);
  final apiClient = ApiClient(
    httpClient: http.Client(),
    baseUrl: baseUrl,
    getToken: (refresh) => authRepository.getIdToken(forceRefresh: refresh),
  );
  final profileRepository = ApiProfileRepository(apiClient);
  final invoiceRepository = ApiInvoiceRepository(apiClient);
  final dashboardRepository = ApiDashboardRepository(apiClient);

  final documentOpener = DocumentOpener();

  await initializeDateFormatting('es');

  runApp(
    MultiProvider(
      providers: [
        // Para el detalle de factura, que pide sus datos sin un ChangeNotifier.
        Provider<InvoiceRepository>.value(value: invoiceRepository),
        Provider<DocumentOpener>.value(value: documentOpener),
        ChangeNotifierProvider(
          create: (_) => InvoicesProvider(invoiceRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => DashboardProvider(dashboardRepository),
        ),
        ChangeNotifierProvider(
          create: (context) => UploadProvider(
            invoiceRepository,
            onFinished: () {
              context.read<InvoicesProvider>().refresh();
              context.read<DashboardProvider>().refresh();
            },
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => SessionProvider(
            authRepository,
            profileRepository,
            // Al cerrar sesión no puede quedar nada del cliente anterior
            onSignedOut: () {
              context.read<InvoicesProvider>().clear();
              context.read<DashboardProvider>().clear();
              context.read<UploadProvider>().clear();
              documentOpener.clear();
            },
          )..start(),
        ),
      ],
      child: const MainApp(),
    ),
  );
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppStyles.appTheme,
      home: const AuthGate(),
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
