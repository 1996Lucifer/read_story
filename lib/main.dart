// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';

// import 'ui/story_selection_screen.dart';

// void main() {
//   WidgetsFlutterBinding.ensureInitialized();

//   // Set preferred orientations
//   SystemChrome.setPreferredOrientations([
//     DeviceOrientation.portraitUp,
//     DeviceOrientation.portraitDown,
//   ]);

//   // Set system UI overlay style for immersive dark theme
//   SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
//     statusBarColor: Colors.transparent,
//     statusBarIconBrightness: Brightness.light,
//     systemNavigationBarColor: Color(0xFF0D0D1A),
//     systemNavigationBarIconBrightness: Brightness.light,
//   ));

//   runApp(const ReadAlongApp());
// }

// class ReadAlongApp extends StatelessWidget {
//   const ReadAlongApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Read Story - Sanskrit & Hindi',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         useMaterial3: true,
//         brightness: Brightness.dark,
//         colorScheme: const ColorScheme.dark(
//           primary: Color(0xFF8B5CF6),
//           secondary: Color(0xFF10B981),
//           surface: Color(0xFF1A1A2E),
//         ),
//         scaffoldBackgroundColor: const Color(0xFF0D0D1A),
//         appBarTheme: const AppBarTheme(
//           backgroundColor: Colors.transparent,
//           elevation: 0,
//           centerTitle: true,
//         ),
//       ),
//       home: const StorySelectionScreen(),
//     );
//   }
// }

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'services/connectivity_service.dart';
import 'services/language_service.dart';
import 'services/user_stats_service.dart';
import 'ui/admin/remote_config_admin_screen.dart';
import 'ui/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set preferred orientations
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI overlay style for immersive dark theme
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0D0D1A),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const ReadAlongApp());
}

class ReadAlongApp extends StatefulWidget {
  const ReadAlongApp({super.key});

  @override
  State<ReadAlongApp> createState() => _ReadAlongAppState();
}

class _ReadAlongAppState extends State<ReadAlongApp> {
  final LanguageService _languageService = LanguageService();
  final ConnectivityService _connectivityService = ConnectivityService();
  final UserStatsService _userStatsService = UserStatsService();
  Locale _locale = const Locale('hi'); // Default to Hindi

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _languageService.addListener(_onLanguageChanged);
    // Listen for connectivity changes to sync when coming online
    _connectivityService.addListener(_onConnectivityChanged);
  }

  @override
  void dispose() {
    _languageService.removeListener(_onLanguageChanged);
    _connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    final locale = await _languageService.loadSavedLanguage();
    setState(() {
      _locale = locale;
    });
  }

  void _onLanguageChanged() {
    setState(() {
      _locale = _languageService.currentLocale ?? const Locale('hi');
    });
  }

  /// When connectivity changes (online), sync pending operations to Firebase
  void _onConnectivityChanged() {
    if (_connectivityService.isOnline) {
      print('📶 Back online - syncing pending changes');
      _userStatsService.syncPendingToFirestore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Read Story - Sanskrit & Hindi',
      debugShowCheckedModeBanner: false,
      locale: _locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Declare all supported locales
      // Material/Cupertino will fallback to Hindi for Sanskrit since Flutter doesn't have sa localizations
      supportedLocales: const [
        Locale('en', ''), // English
        Locale('hi', ''), // Hindi
        Locale('sa', ''), // Sanskrit (will use Hindi for Material widgets)
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        // If Sanskrit is requested, return Hindi for Material widgets
        // Our AppLocalizations will still load Sanskrit strings via LanguageService
        if (locale?.languageCode == 'sa') {
          return const Locale('hi', '');
        }

        // For other locales, use standard resolution
        for (var supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale?.languageCode) {
            return supportedLocale;
          }
        }

        // Default fallback to Hindi
        return const Locale('hi', '');
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          secondary: Color(0xFF10B981),
          surface: Color(0xFF1A1A2E),
        ),
        scaffoldBackgroundColor: const Color(0xFF0D0D1A),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: const SplashScreen(),
      routes: {
        '/admin': (context) => const RemoteConfigAdminScreen(),
      },
    );
  }
}
