import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/firebase_config.dart';

void main() {
  const completeWeb = <String, String>{
    'FIREBASE_API_KEY': 'api-key',
    'FIREBASE_APP_ID': '1:123:web:abc',
    'FIREBASE_MESSAGING_SENDER_ID': '123',
    'FIREBASE_PROJECT_ID': 'habit-tracker-test',
    'FIREBASE_AUTH_DOMAIN': 'habit-tracker-test.firebaseapp.com',
  };

  const completeNative = <String, String>{
    'FIREBASE_API_KEY': 'api-key',
    'FIREBASE_APP_ID': '1:123:android:abc',
    'FIREBASE_MESSAGING_SENDER_ID': '123',
    'FIREBASE_PROJECT_ID': 'habit-tracker-test',
  };

  group('firebaseConfigError', () {
    test('web rejects an empty configuration with setup instructions', () {
      final error = firebaseConfigError(defines: const {}, isWeb: true);

      expect(error, isNotNull);
      expect(error, contains('No Firebase web configuration'));
      expect(error, contains('firebase_defines.json'));
      expect(error, contains('--dart-define-from-file'));
    });

    test('native allows an empty configuration for platform config files', () {
      expect(firebaseConfigError(defines: const {}, isWeb: false), isNull);
    });

    test('web accepts the required defines without optional ones', () {
      expect(firebaseConfigError(defines: completeWeb, isWeb: true), isNull);
    });

    test('web requires FIREBASE_AUTH_DOMAIN', () {
      final defines = Map<String, String>.from(completeWeb)
        ..remove('FIREBASE_AUTH_DOMAIN');

      final error = firebaseConfigError(defines: defines, isWeb: true);

      expect(error, contains('FIREBASE_AUTH_DOMAIN'));
      expect(error, isNot(contains('FIREBASE_API_KEY')));
    });

    test('native accepts the four required defines', () {
      expect(
        firebaseConfigError(defines: completeNative, isWeb: false),
        isNull,
      );
    });

    test('native rejects partial defines and lists every missing key', () {
      final error = firebaseConfigError(
        defines: const {'FIREBASE_API_KEY': 'api-key'},
        isWeb: false,
      );

      expect(error, contains('Incomplete Firebase configuration'));
      expect(error, contains('FIREBASE_APP_ID'));
      expect(error, contains('FIREBASE_MESSAGING_SENDER_ID'));
      expect(error, contains('FIREBASE_PROJECT_ID'));
      expect(error, isNot(contains('FIREBASE_API_KEY')));
    });

    test('optional-only defines do not silently fall back to native files', () {
      final error = firebaseConfigError(
        defines: const {'FIREBASE_STORAGE_BUCKET': 'bucket.appspot.com'},
        isWeb: false,
      );

      expect(error, contains('Incomplete Firebase configuration'));
      expect(error, contains('FIREBASE_API_KEY'));
    });

    test('treats whitespace-only values as missing', () {
      final defines = Map<String, String>.from(completeWeb)
        ..['FIREBASE_API_KEY'] = '   ';

      final error = firebaseConfigError(defines: defines, isWeb: true);

      expect(error, contains('FIREBASE_API_KEY'));
    });

    test('ignores extra keys and checks only required ones', () {
      final defines = Map<String, String>.from(completeNative)
        ..['GOOGLE_WEB_CLIENT_ID'] = '';
      expect(firebaseConfigError(defines: defines, isWeb: false), isNull);
    });
  });

  group('googleSignInConfigError', () {
    test('web requires a non-empty client ID', () {
      final error = googleSignInConfigError(isWeb: true, webClientId: '');

      expect(error, contains('not configured for this web build'));
      expect(error, contains('GOOGLE_WEB_CLIENT_ID'));
      expect(
        googleSignInConfigError(isWeb: true, webClientId: '   '),
        isNotNull,
      );
    });

    test('web accepts a configured client ID', () {
      expect(
        googleSignInConfigError(
          isWeb: true,
          webClientId: '123.apps.googleusercontent.com',
        ),
        isNull,
      );
    });

    test('native uses platform configuration files', () {
      expect(googleSignInConfigError(isWeb: false, webClientId: ''), isNull);
      expect(
        googleSignInConfigError(isWeb: false, webClientId: 'client-id'),
        isNull,
      );
    });
  });
}
