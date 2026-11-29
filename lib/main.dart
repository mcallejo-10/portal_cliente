import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:portal_cliente/firebase_options.dart';
import 'package:portal_cliente/screens/splash_screen.dart';
import 'package:portal_cliente/styles/app_styles.dart';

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

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(theme: AppStyles.appTheme, home: const SplashScreen());
  }
}
