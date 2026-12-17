import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/firebase_config.dart';
import 'package:habit_tracker/screens/auth/login_screen.dart';
import 'package:habit_tracker/screens/home_screen.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:habit_tracker/theme/app_theme.dart';
import 'package:habit_tracker/theme/theme_controller.dart';
import 'package:habit_tracker/widgets/configuration_error_app.dart';
import 'package:provider/provider.dart';

const String _firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const String _firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
const String _firebaseMessagingSenderId = String.fromEnvironment(
  'FIREBASE_MESSAGING_SENDER_ID',
);
const String _firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
const String _firebaseAuthDomain = String.fromEnvironment(
  'FIREBASE_AUTH_DOMAIN',
);
const String _firebaseStorageBucket = String.fromEnvironment(
  'FIREBASE_STORAGE_BUCKET',
);
const String _firebaseMeasurementId = String.fromEnvironment(
  'FIREBASE_MEASUREMENT_ID',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configError = firebaseConfigError(
    defines: const {
      'FIREBASE_API_KEY': _firebaseApiKey,
      'FIREBASE_APP_ID': _firebaseAppId,
      'FIREBASE_MESSAGING_SENDER_ID': _firebaseMessagingSenderId,
      'FIREBASE_PROJECT_ID': _firebaseProjectId,
      'FIREBASE_AUTH_DOMAIN': _firebaseAuthDomain,
      'FIREBASE_STORAGE_BUCKET': _firebaseStorageBucket,
      'FIREBASE_MEASUREMENT_ID': _firebaseMeasurementId,
    },
    isWeb: kIsWeb,
  );
  if (configError != null) {
    runApp(ConfigurationErrorApp(message: configError));
    return;
  }
  try {
    await _initializeFirebase();
  } catch (error) {
    runApp(ConfigurationErrorApp(message: error.toString()));
    return;
  }
  runApp(const MyApp());
}

bool get _hasExplicitFirebaseOptions =>
    _firebaseApiKey.trim().isNotEmpty &&
    _firebaseAppId.trim().isNotEmpty &&
    _firebaseMessagingSenderId.trim().isNotEmpty &&
    _firebaseProjectId.trim().isNotEmpty;

Future<void> _initializeFirebase() async {
  if (_hasExplicitFirebaseOptions) {
    final authDomain = _firebaseAuthDomain.trim();
    final storageBucket = _firebaseStorageBucket.trim();
    final measurementId = _firebaseMeasurementId.trim();
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: _firebaseApiKey.trim(),
        appId: _firebaseAppId.trim(),
        messagingSenderId: _firebaseMessagingSenderId.trim(),
        projectId: _firebaseProjectId.trim(),
        authDomain: authDomain.isEmpty ? null : authDomain,
        storageBucket: storageBucket.isEmpty ? null : storageBucket,
        measurementId: measurementId.isEmpty ? null : measurementId,
      ),
    );
    return;
  }
  await Firebase.initializeApp();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => ThemeController()),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            title: 'Habit Tracker',
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.mode,
            home: const _AuthGate(),
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: Provider.of<AuthService>(context, listen: false).isUserLoggedIn(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final bool isLoggedIn = snapshot.data ?? false;
        return isLoggedIn ? const HomeScreen() : const LoginScreen();
      },
    );
  }
}
