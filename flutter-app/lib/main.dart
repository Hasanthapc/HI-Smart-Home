import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HiSmartHomeApp());
}

class HiSmartHomeApp extends StatelessWidget {
  const HiSmartHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HI Smart Home',
      debugShowCheckedModeBanner: false,
      theme: buildHiSmartHomeTheme(),
      home: const SplashScreen(),
    );
  }
}
