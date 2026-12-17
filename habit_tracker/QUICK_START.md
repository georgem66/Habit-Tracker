# Habit Tracker - Quick Start

For full details, Firestore rules, and troubleshooting see [SETUP.md](SETUP.md).

## 1. Prerequisites

- Flutter 3.38.9 stable (or a version satisfying Dart `>=3.8.0 <4.0.0` and
  Flutter `>=3.27.0`)
- A Firebase project with **Email/Password** and **Google** auth enabled and a
  **Cloud Firestore** database created

## 2. Add Firestore rules

In Firebase console -> Firestore Database -> Rules, publish:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null
        && request.auth.uid == userId;
      match /habits/{habitId} {
        allow read, write: if request.auth != null
          && request.auth.uid == userId;
      }
    }
  }
}
```

## 3. Configure credentials

**Web (fastest):**

```bash
cd habit_tracker
cp firebase_defines.example.json firebase_defines.json
# edit firebase_defines.json with your Firebase web app values
# (GOOGLE_WEB_CLIENT_ID is optional unless using Google sign-in)
flutter pub get
flutter run -d chrome --dart-define-from-file=firebase_defines.json
```

On web, five keys are required: `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
`FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, and
`FIREBASE_AUTH_DOMAIN`; storage bucket and measurement ID are optional. On
native, leave all `FIREBASE_*` defines unset to use platform config files, or
supply the four non-domain keys; partial sets are rejected with a list of the
missing keys.

**Android:** place `google-services.json` in `android/app/` (the Google
Services Gradle plugin is already configured) and run `flutter run -d android`.

**iOS:** add `GoogleService-Info.plist` to the Runner target in Xcode and add
the `REVERSED_CLIENT_ID` URL scheme to `Info.plist` for Google sign-in, then
`flutter run`.

`firebase_defines.json`, `google-services.json`, and
`GoogleService-Info.plist` are gitignored. Do not commit them.

## 4. Try the app

1. Sign up with email/password, or use Google sign-in.
2. On the home screen, tap **+** (or **Add Your First Habit**) to create a
   habit; suggestion rows fill the form for you.
3. Tap **Mark as Complete** on a habit: you earn 10 points, the streak updates,
   and a quote + confetti dialog appears. A habit can only be completed once per
   day.
4. Free accounts can create up to 3 habits. The home banner opens **Premium**
   (demo): it sets `isPremium: true` / `maxHabits: 10` in Firestore with no
   payment processed.
5. Tap the pencil icon on a habit card to edit its title or description; the
   completion history and streak are kept.
6. Tap the profile icon for points, plan info, and sign out. On the Profile
   screen, tap the pencil next to your name to edit it, or choose **System**,
   **Light**, or **Dark** under **Appearance** (saved locally on the device).

## 5. Verify

```bash
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release
```

There are 155 tests across 15 files, none needing Firebase config or network
access. The CI workflow is configured to run these same checks using Flutter
3.38.9.

## Troubleshooting

If the app shows **Firebase setup required**, the screen's message lists any
missing/blank `FIREBASE_*` keys detected before initialization or the
underlying `Firebase.initializeApp` error. Usually this means a missing
`firebase_defines.json` value or missing platform config file; remember that
compile-time defines require a rebuild/restart, not just hot reload. See
[SETUP.md](SETUP.md#4-troubleshooting).
