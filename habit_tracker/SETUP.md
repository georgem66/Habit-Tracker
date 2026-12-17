# Habit Tracker - Setup Guide

This guide covers the Firebase project, credentials, Firestore rules, and local
run instructions needed to use the app. `main.dart` validates compile-time
Firebase configuration with `firebaseConfigError` (`lib/firebase_config.dart`)
before initializing, and shows a **Firebase setup required** screen
(`ConfigurationErrorApp`) with the missing keys or underlying error when
configuration is absent, partial, or invalid, so a missing configuration does
not crash the app.

## 1. Prerequisites

- Flutter 3.38.9 stable (the version used in CI) or another Flutter release
  satisfying `pubspec.yaml` / `pubspec.lock`: Dart `>=3.8.0 <4.0.0`,
  Flutter `>=3.27.0`.
- A Firebase project (the Spark/free tier is enough for Authentication and
  Cloud Firestore).
- For web: Chrome. For Android: Android Studio / Android SDK. For iOS: macOS
  with Xcode and CocoaPods (iOS builds are not exercised in CI).

All commands below are run from `habit_tracker/` unless stated otherwise.

## 2. Firebase project setup

1. Create a project in the [Firebase console](https://console.firebase.google.com/).
2. **Authentication -> Sign-in method**: enable **Email/Password** and
   **Google**.
3. **Firestore Database**: create a database (production or test mode; you will
   replace the rules in step 3).

### Firestore data model

```text
users/{userId}
  id: string
  email: string
  displayName: string
  points: number            # +10 per habit completion (client-written)
  isPremium: boolean
  maxHabits: number         # 3 for free, 10 for demo Premium

users/{userId}/habits/{habitId}
  id: string
  title: string
  description: string
  createdAt: Timestamp
  completedDates: Timestamp[]
  currentStreak: number     # also recalculated from completedDates on read
```

### Firestore security rules

Habits are stored in a **subcollection** under `users/{userId}`, so the rules
must nest the `habits` match inside the `users` match. The rules below restrict
each signed-in user to their own profile and habits; they do not validate field
values (see the limitations in `README.md`).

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

Publish these rules in **Firestore Database -> Rules** before running the app.
(The previous documentation's rule on a top-level `/habits/{habitId}` path did
not protect the actual nested data and has been corrected here.)

## 3. Configure the app

The app supports two configuration paths. You can use either one; they can also
coexist.

### Option A - Compile-time defines (recommended for web)

1. Copy the template:

   ```bash
   cp firebase_defines.example.json firebase_defines.json
   ```

   `firebase_defines.json` is listed in `.gitignore`; do not commit real
   values.

2. In the Firebase console, add a **Web app** (`</>` icon) to the project and
   copy the `firebaseConfig` values into the file:

   ```json
   {
     "FIREBASE_API_KEY": "AIza...",
     "FIREBASE_APP_ID": "1:1234567890:web:abcdef123456",
     "FIREBASE_MESSAGING_SENDER_ID": "1234567890",
     "FIREBASE_PROJECT_ID": "your-project-id",
     "FIREBASE_AUTH_DOMAIN": "your-project-id.firebaseapp.com",
     "FIREBASE_STORAGE_BUCKET": "your-project-id.appspot.com",
     "GOOGLE_WEB_CLIENT_ID": "1234567890-abcdef.apps.googleusercontent.com"
   }
   ```

   - On web, `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
     `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, and
     `FIREBASE_AUTH_DOMAIN` must all be non-empty.
     `FIREBASE_STORAGE_BUCKET` and `FIREBASE_MEASUREMENT_ID` are optional.
   - On native platforms the four keys `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
     `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID` activate this
     path; `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`, and
     `FIREBASE_MEASUREMENT_ID` are optional.
   - Defining only some of the required keys is treated as an error (shown on
     the setup-required screen with the missing key names) instead of silently
     falling back to native config files or initializing without auth domain.
   - `GOOGLE_WEB_CLIENT_ID` is the OAuth **Web client ID** used by
     `GoogleSignIn` on web (Google Cloud console -> APIs & Services ->
     Credentials, or the `client_type: 3` entry in `google-services.json`). It
     can be left empty if you only use email/password.
3. Run or build with the file:

   ```bash
   flutter pub get
   flutter run -d chrome --dart-define-from-file=firebase_defines.json
   flutter build web --release --dart-define-from-file=firebase_defines.json
   ```

   `--dart-define` values are compile-time constants. After editing the file,
   stop and rebuild/restart the app; hot reload alone will not pick up changes.

### Option B - Native configuration files (Android / iOS)

If no `FIREBASE_*` defines are set, `main.dart` calls
`Firebase.initializeApp()` without options and Firebase reads the platform
configuration files. This is the standard path for Android and iOS. Partial
`FIREBASE_*` defines are rejected before initialization and listed on the
setup-required screen.

#### Android

1. The Android application ID is currently `com.example.habit_tracker`
   (`android/app/build.gradle.kts`). Change `namespace`/`applicationId` first if
   you want your own ID.
2. Register an Android app in Firebase with that package name.
3. Download `google-services.json` and place it at
   `android/app/google-services.json` (gitignored). The project already applies
   the Google Services Gradle plugin (`com.google.gms.google-services` 4.4.2)
   in `android/settings.gradle.kts` and `android/app/build.gradle.kts`, and the
   main `AndroidManifest.xml` includes the `INTERNET` permission.
4. For Google Sign-In, add your debug signing SHA-1 fingerprint in Firebase
   project settings (Project settings -> Your apps -> Android -> Add
   fingerprint). You can print fingerprints with:

   ```bash
   cd android && ./gradlew signingReport
   ```

   If the Gradle wrapper has not been generated yet, running any
   `flutter build apk` / `flutter run` once generates the wrapper files.
5. Download the refreshed `google-services.json` if Firebase asks you to, then:

   ```bash
   flutter pub get
   flutter run -d android
   ```

#### iOS

1. The iOS bundle identifier is `com.example.habitTracker` (change it in Xcode
   if desired). Register an iOS app in Firebase with that bundle ID.
2. Download `GoogleService-Info.plist`, add it to `ios/Runner/` and include it
   in the Runner target in Xcode. It is gitignored.
3. For Google Sign-In, add a URL scheme to `ios/Runner/Info.plist` using the
   `REVERSED_CLIENT_ID` value from `GoogleService-Info.plist`:

   ```xml
   <key>CFBundleURLTypes</key>
   <array>
     <dict>
       <key>CFBundleTypeRole</key>
       <string>Editor</string>
       <key>CFBundleURLSchemes</key>
       <array>
         <string>com.googleusercontent.apps.YOUR-REVERSED-CLIENT-ID</string>
       </array>
     </dict>
   </array>
   ```

4. Run `flutter pub get` and `flutter run` on an iOS simulator/device. iOS
   builds require Xcode and CocoaPods, and are not verified by this project's
   CI.

#### Web without dart-defines

Web cannot read native config files. Either use Option A, or wire your own
generated `firebase_options.dart` into `main.dart` (not included, because it
contains project-specific values). With no configuration at all on web, the
app displays the setup-required screen with the error message.

#### macOS, Linux, Windows

The repository contains the default Flutter platform folders for these
targets, but they are not configured for Firebase and are not supported/tested
by the documentation or CI.

## 4. Troubleshooting

### `[core/no-app] No Firebase App '[DEFAULT]' has been created`

`firebaseConfigError` runs before initialization, and any `initializeApp()`
failure is caught. Both cases render the **Firebase setup required** screen
(`ConfigurationErrorApp`) containing the validation message or underlying
error. Check that:

- The `FIREBASE_*` keys are spelled exactly as in
  `firebase_defines.example.json`. Web requires all five of
  `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`,
  `FIREBASE_PROJECT_ID`, and `FIREBASE_AUTH_DOMAIN`; native builds with any
  `FIREBASE_*` define need at least the four non-domain keys. Empty or
  whitespace-only values count as missing, and the screen lists missing keys.
- You rebuilt the app after changing compile-time defines.
- On Android, `android/app/google-services.json` exists and matches the
  application ID; the Google Services plugin is applied (already in this repo).
- On iOS, `GoogleService-Info.plist` is present in the Runner target.

### `permission-denied` when reading or writing habits

Publish the nested rules from section 2. Firestore rules for a top-level
`/habits/{habitId}` collection do not apply to
`/users/{userId}/habits/{habitId}`. Also make sure the signed-in user's
`users/{uid}` document exists; the app creates it on sign-up and first
Google sign-in.

### Google sign-in fails on web

Set `GOOGLE_WEB_CLIENT_ID` in `firebase_defines.json`, enable Google in
Firebase Authentication, and make sure the authorised redirect domains include
your dev host (for `flutter run -d chrome`, Firebase usually accepts
`localhost`; for `flutter run -d web-server` check the port/host). Popup
blockers can also cancel the flow.

### `popup-closed-by-user` or cancelled Google sign-in

The login screen treats cancellation as a non-error and re-enables the button.

## 5. Using the app: habits, profile, appearance, and demo Premium

- Free accounts can create up to 3 habits. The creation screen displays the
  current limit.
- The fourth habit attempt on a free account shows a message pointing to
  Premium.
- Tap the pencil icon on a habit card to open **Edit Habit**, change the title
  or description, and save. Completed dates, the streak, and the creation time
  are preserved, and the home screen confirms with a "Habit updated." snackbar.
- The Profile screen shows the display name, email, points, plan/habit limit,
  and a **Sign Out** action. Tap the pencil next to the name to edit it in a
  validated dialog (non-blank, up to 50 characters); a "Display name updated."
  snackbar confirms success, and failures keep the old name.
- Under **Appearance**, choose **System**, **Light**, or **Dark**. The choice is
  saved locally on the device with `shared_preferences` (key `theme_mode`) and
  restored the next time the app starts.
- Tapping the Premium banner on the home screen opens the Premium screen.
  **Enable Premium (Demo)** writes `isPremium: true` and `maxHabits: 10` to
  `users/{uid}` and returns to the home screen, which refreshes the profile and
  banner. No payment is processed. There is no downgrade button in the app.

## 6. Quotes asset format

`assets/quotes.json` is a **top-level JSON array** (not an object containing a
`quotes` key):

```json
[
  {
    "text": "The secret of getting ahead is getting started.",
    "author": "Mark Twain"
  },
  { "text": "Well begun is half done.", "author": "Aristotle" }
]
```

`author` is optional. Entries without a non-empty `text` are skipped. If the
asset is missing, malformed, or empty, `QuoteService` falls back to five
built-in quotes. A new random quote is shown in the completion dialog.

## 7. Verification commands

```bash
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter test --coverage   # optional; writes gitignored coverage/lcov.info
flutter build web --release
```

`flutter pub get --enforce-lockfile` verifies that `pubspec.lock` is in sync
without modifying it. `flutter test` runs 155 tests across 15 files entirely
against in-memory Firebase fakes (`fake_cloud_firestore`, `firebase_auth_mocks`,
`mocktail` in `dev_dependencies`) and `shared_preferences` mock values, so it
needs no Firebase project or network access. Test groups:

- Models, streak rules, and quote mapping (`test/models_test.dart`), validators
  (`test/validators_test.dart`), persisted theme mode
  (`test/theme_controller_test.dart`), quote asset loading/fallback
  (`test/quote_service_test.dart`).
- Firebase and Google config validation (`test/firebase_config_test.dart`) and
  the setup-required screen (`test/configuration_error_app_test.dart`).
- Auth/profile flows and sign-up rollback (`test/auth_service_test.dart`) and
  habit CRUD/limits/completion (`test/habit_service_test.dart`).
- Widgets (`test/widgets_test.dart`) and every screen: login, sign-up, home,
  habit creation/edit, profile, Premium (`test/*_screen_test.dart`).

`flutter test --coverage` measured 97.07% line coverage over the exercised
`lib/` files (1261/1299 lines); `lib/main.dart` is not loaded by tests and is
not included in that figure.

The CI workflow at `.github/workflows/ci.yml` is configured to run
`flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`,
`flutter analyze`, `flutter test`, and `flutter build web --release` on
Flutter 3.38.9 (pinned `subosito/flutter-action` commit). Note that the CI
build does not supply Firebase credentials; the web build only needs to
compile, and running the built app without configuration shows the setup
screen.

## 8. Where configuration lives

| File | Purpose |
| --- | --- |
| `lib/main.dart` | Reads compile-time `FIREBASE_*` defines, validates them, then initializes Firebase or shows the setup screen. |
| `lib/firebase_config.dart` | `firebaseConfigError` and `googleSignInConfigError` validation helpers. |
| `lib/widgets/configuration_error_app.dart` | `ConfigurationErrorApp` setup-required fallback screen. |
| `lib/services/auth_service.dart` | Firebase Auth, Google Sign-In (web client ID via `GOOGLE_WEB_CLIENT_ID`), user document provisioning, demo premium update. |
| `lib/services/habit_service.dart` | Habit CRUD, update, 3/10 limit check, transactional completion + 10 points, `Timestamp` writes. |
| `lib/theme/theme_controller.dart` | Persists the System/Light/Dark appearance locally (`shared_preferences`, key `theme_mode`); no Firebase config needed. |
| `lib/utils/validators.dart` | Shared email, password, display-name, and habit-title validation messages. |
| `firebase_defines.example.json` | Template for `--dart-define-from-file`. |
| `android/app/google-services.json` | Your Android Firebase config (gitignored, you provide it). |
| `ios/Runner/GoogleService-Info.plist` | Your iOS Firebase config (gitignored, you provide it). |
