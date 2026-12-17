const List<String> webRequiredFirebaseDefines = [
  'FIREBASE_API_KEY',
  'FIREBASE_APP_ID',
  'FIREBASE_MESSAGING_SENDER_ID',
  'FIREBASE_PROJECT_ID',
  'FIREBASE_AUTH_DOMAIN',
];

const List<String> nativeRequiredFirebaseDefines = [
  'FIREBASE_API_KEY',
  'FIREBASE_APP_ID',
  'FIREBASE_MESSAGING_SENDER_ID',
  'FIREBASE_PROJECT_ID',
];

/// Validates compile-time Firebase defines before initialising Firebase.
///
/// Returns `null` when the configuration is usable. An empty defines map is
/// allowed on native platforms (Firebase reads native config files), while web
/// has no native config file path so it needs the defines. Partial defines are
/// always treated as an error so a typo cannot silently fall back to the wrong
/// configuration source.
String? firebaseConfigError({
  required Map<String, String> defines,
  required bool isWeb,
}) {
  final anyProvided = defines.values.any((value) => value.trim().isNotEmpty);
  if (!anyProvided) {
    if (isWeb) {
      return 'No Firebase web configuration was provided. Copy '
          'firebase_defines.example.json to firebase_defines.json, fill in '
          'your Firebase web app values, and run with '
          '--dart-define-from-file=firebase_defines.json.';
    }
    return null;
  }

  final required = isWeb
      ? webRequiredFirebaseDefines
      : nativeRequiredFirebaseDefines;
  final missing = [
    for (final key in required)
      if ((defines[key] ?? '').trim().isEmpty) key,
  ];
  if (missing.isEmpty) {
    return null;
  }

  return 'Incomplete Firebase configuration. Missing: '
      '${missing.join(', ')}. Check firebase_defines.json and rebuild.';
}

/// Returns a user-facing error when Google sign-in cannot work on this build.
///
/// Native builds read the OAuth client from their platform configuration
/// files, while web builds need the Web client ID passed at compile time.
String? googleSignInConfigError({
  required bool isWeb,
  required String webClientId,
}) {
  if (!isWeb || webClientId.trim().isNotEmpty) {
    return null;
  }
  return 'Google sign-in is not configured for this web build. '
      'Set GOOGLE_WEB_CLIENT_ID and rebuild.';
}
