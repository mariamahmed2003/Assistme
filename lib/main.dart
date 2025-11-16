import 'package:assistive_app_for_people_with_disabilities/screens/auth/sign_in_screen.dart';
import 'package:assistive_app_for_people_with_disabilities/screens/settings/profile_information_screen.dart';
import 'package:assistive_app_for_people_with_disabilities/screens/splash_screen.dart';
import 'package:assistive_app_for_people_with_disabilities/services/camera_service.dart';
import 'package:assistive_app_for_people_with_disabilities/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';

// 🌍 Language imports
import 'package:provider/provider.dart';
import 'services/language_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // ✅ Initialize cameras
  await CameraService.initializeCameras();

  // ✅ Lock orientation to portrait only
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Optional: get camera list
  final cameras = await availableCameras();
  CameraService.cameras = cameras;

  // ⭐ Wrap your existing app with Provider
  runApp(
    ChangeNotifierProvider(
      create: (_) => LanguageService(),
      child: const AssistMeAppWrapper(),
    ),
  );
}

/// This wrapper allows language to rebuild MaterialApp
class AssistMeAppWrapper extends StatelessWidget {
  const AssistMeAppWrapper({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageService>(
      builder: (context, languageService, child) {
        return const AssistMeApp();
      },
    );
  }
}

// ⭐ YOUR ORIGINAL APP (ONLY LANGUAGE ADDED INSIDE THIS CLASS)
class AssistMeApp extends StatelessWidget {
  const AssistMeApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 🌍 ADDED: Get language provider
    final lang = Provider.of<LanguageService>(context);

    return MaterialApp(
      // 🌍 ADDED: App title changes based on selected language
      title: lang.translate('Assistme'),

      // 🌍 ADDED: Update MaterialApp locale to selected language
      locale: Locale(lang.currentLanguageCode),

      supportedLocales: const [Locale('en'), Locale('ar')],

      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.white,
      ),

      // navigation routes
      routes: {
        '/signin': (context) => const SignInScreen(),
        '/profile': (context) => const ProfileInformationScreen(),
      },

      // default screen
      home: const SplashScreen(),
    );
  }
}
