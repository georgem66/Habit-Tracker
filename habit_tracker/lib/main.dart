import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:habit_tracker/screens/auth/login_screen.dart';
import 'package:habit_tracker/screens/home_screen.dart';
import 'package:habit_tracker/services/auth_service.dart';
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
  try {
    await _initializeFirebase();
  } catch (error) {
    runApp(_ConfigurationErrorApp(message: error.toString()));
    return;
  }
  runApp(const MyApp());
}

bool get _hasExplicitFirebaseOptions =>
    _firebaseApiKey.isNotEmpty &&
    _firebaseAppId.isNotEmpty &&
    _firebaseMessagingSenderId.isNotEmpty &&
    _firebaseProjectId.isNotEmpty;

Future<void> _initializeFirebase() async {
  if (_hasExplicitFirebaseOptions) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _firebaseApiKey,
        appId: _firebaseAppId,
        messagingSenderId: _firebaseMessagingSenderId,
        projectId: _firebaseProjectId,
        authDomain: _firebaseAuthDomain.isEmpty ? null : _firebaseAuthDomain,
        storageBucket: _firebaseStorageBucket.isEmpty
            ? null
            : _firebaseStorageBucket,
        measurementId: _firebaseMeasurementId.isEmpty
            ? null
            : _firebaseMeasurementId,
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
      providers: [ChangeNotifierProvider(create: (_) => AuthService())],
      child: MaterialApp(
        title: 'Habit Tracker',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            primary: Colors.blue,
            secondary: Colors.green,
          ),
          visualDensity: VisualDensity.adaptivePlatformDensity,
          useMaterial3: true,
        ),
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: Provider.of<AuthService>(
        context,
        listen: false,
      ).isUserLoggedIn(),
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

class _ConfigurationErrorApp extends StatelessWidget {
  final String message;

  const _ConfigurationErrorApp({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Habit Tracker',
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.settings_suggest,
                  size: 64,
                  color: Colors.blue,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Firebase setup required',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Add your Firebase configuration files or pass the '
                  'FIREBASE_* --dart-define values, then rebuild the app. '
                  'See SETUP.md for details.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
