# Habit Tracker (Flutter app)

A small Flutter habit tracker using Firebase Authentication and Cloud Firestore.
It is a portfolio project: real authentication and Firestore persistence, plus a
simulated Premium upgrade with no payment processing.

## What the app does

- **Auth**: email/password sign-up and login, Google sign-in, sign out. Friendly
  error messages for common Firebase Auth failures.
- **Habits**: create a habit (title + optional description) from the home screen,
  choosing from four built-in suggestions if desired. Free accounts are limited
  to 3 habits.
- **Completion**: mark a habit complete once per calendar day. Each completion
  awards 10 points and updates the habit's streak.
- **Streaks**: the streak counts consecutive completed days ending today. If
  today is not completed yet but yesterday was, the streak is still counted from
  yesterday. Completed dates are normalised to calendar days, de-duplicated, and
  future dates are ignored.
- **Realtime list**: the home screen listens to Firestore with a stream
  (`users/{uid}/habits` ordered by `createdAt` descending) and shows loading,
  error/retry, empty, and populated states.
- **Celebration**: completing a habit opens a quote dialog with a short confetti
  animation, the points earned, and a random quote.
- **Quotes**: loaded from `assets/quotes.json` (a JSON array of
  `{"text": "...", "author": "..."}`, author optional) with built-in fallback
  quotes if loading fails.
- **Profile**: shows name, email, points, plan/habit limit, and sign out.
- **Demo Premium**: the Premium screen sets `isPremium: true` +
  `maxHabits: 10` directly in Firestore (limit 3 -> 10). It explicitly states
  that no payment is processed.

## Limitations

- **Premium is a demo, not billing.** There is no `in_app_purchase`
  integration, subscription state, or downgrade UI. Premium is a one-way toggle
  in the app.
- **Client-side trust.** Points, streaks, premium status, and the 3/10 habit
  limit are computed by the client. Firestore rules restrict access to the
  signed-in user's own documents, but they do not validate field values, so a
  user could modify their own profile through the Firestore API. Add Cloud
  Functions or stricter rules for production use.
- **Not included**: local notifications/reminders, dark-theme switch, advanced
  statistics, habit editing UI (`HabitService.updateHabit` exists but no screen
  calls it), profile editing, offline-first UI beyond what the Firebase SDKs
  provide.
- **Platforms.** Android, iOS, and web are the intended targets. Platform
  folders for macOS, Linux, and Windows exist from the Flutter template but are
  not configured for Firebase and are not tested. CI verifies static analysis,
  tests, and a web release build only; Android/iOS builds require your own
  Firebase configuration files.

## Tech stack

- Flutter `>=3.27.0`, Dart `>=3.8.0 <4.0.0` (CI uses Flutter 3.38.9 stable)
- `provider` for providing `AuthService`
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`
- `confetti` for the completion dialog animation
- `flutter_lints` for analysis

Dependencies listed in `pubspec.yaml` are the ones actually imported by the
app; unused packages that were previously listed have been removed and
`pubspec.lock` pruned to match.

## Project structure

```text
habit_tracker/
├── lib/
│   ├── main.dart                     # Firebase init guard, auth gate, app theme
│   ├── firebase_config.dart          # Compile-time Firebase/Google config checks
│   ├── exceptions/
│   │   ├── auth_exception.dart       # User-facing auth failure message
│   │   └── habit_limit_exception.dart
│   ├── models/
│   │   ├── habit.dart                # Streak logic + Firestore mapping
│   │   ├── quote.dart
│   │   └── user.dart                 # Profile fields + copyWith
│   ├── screens/
│   │   ├── auth/login_screen.dart
│   │   ├── auth/signup_screen.dart
│   │   ├── habit_creation_screen.dart
│   │   ├── home_screen.dart
│   │   ├── premium_screen.dart
│   │   └── profile_screen.dart
│   ├── services/
│   │   ├── auth_service.dart          # Auth + user document provisioning
│   │   ├── habit_service.dart         # Habit CRUD, completion, points
│   │   └── quote_service.dart         # Asset loading + fallback
│   └── widgets/
│       ├── configuration_error_app.dart  # Setup-required fallback screen
│       ├── habit_card.dart
│       ├── premium_banner.dart
│       ├── quote_popup.dart
│       └── streak_counter.dart
├── assets/
│   ├── images/.gitkeep
│   └── quotes.json
├── test/
│   ├── widget_test.dart              # Models, streaks, quotes, StreakCounter
│   ├── firebase_config_test.dart     # Web/native config validation
│   ├── configuration_error_app_test.dart
│   ├── auth_service_test.dart        # Auth/profile flows with in-memory fakes
│   └── habit_service_test.dart       # Habit CRUD/limits/completion with fakes
├── android/ ios/ web/ macos/ linux/ windows/
├── firebase_defines.example.json      # Template for --dart-define-from-file
├── pubspec.yaml
├── pubspec.lock
├── analysis_options.yaml
├── SETUP.md                           # Firebase + local setup
├── QUICK_START.md
└── PROJECT_SUMMARY.md
```

## Run and verify

Firebase configuration is required to use sign-in and Firestore. See
[SETUP.md](SETUP.md) for the full walkthrough.

```bash
flutter pub get

# Web (recommended local path): copy and fill firebase_defines.example.json
flutter run -d chrome --dart-define-from-file=firebase_defines.json

# Static analysis and tests
flutter analyze
flutter test

# Web release build
flutter build web --release
```

On startup, `main.dart` validates compile-time Firebase defines with
`firebaseConfigError` (`lib/firebase_config.dart`) before initializing:

- Web requires `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
  `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, and
  `FIREBASE_AUTH_DOMAIN`. Storage bucket and measurement ID are optional.
- Native builds may omit all defines so `Firebase.initializeApp()` reads
  platform config files, but partial define sets are rejected instead of being
  silently ignored.

When the required defines are present, startup passes explicit
`FirebaseOptions`; otherwise native builds fall back to platform config files.
If validation fails or `Firebase.initializeApp` throws, the app shows
`ConfigurationErrorApp` ("Firebase setup required") with the missing keys or
underlying error instead of crashing. Web Google sign-in additionally needs a
non-empty `GOOGLE_WEB_CLIENT_ID` (checked by `googleSignInConfigError`).

## Testing

`flutter test` needs no Firebase project or network access. Service tests use
in-memory fakes (`fake_cloud_firestore`, `firebase_auth_mocks`, and `mocktail`,
listed under `dev_dependencies`).

- `test/widget_test.dart`: `UserModel` round-trip/defaults/`copyWith`; `Habit`
  streak rules (today, yesterday grace, gaps, duplicates, future dates, stale
  stored streaks) and `Timestamp` serialization; `Quote.fromMap`/`toString`;
  `QuoteService` asset loading/fallback; `StreakCounter` labels.
- `test/firebase_config_test.dart`: empty/partial/complete web and native define
  sets, required `FIREBASE_AUTH_DOMAIN` on web, whitespace-only values, and
  `googleSignInConfigError` for web vs native.
- `test/configuration_error_app_test.dart`: setup-required screen guidance and
  error detail.
- `test/auth_service_test.dart`: friendly `FirebaseAuthException` mapping;
  sign-up profile creation; sign-in profile reuse and display-name fallback;
  Google cancellation, token forwarding, and profile provisioning; sign-out
  resilience when Google sign-out fails; `updateUserData`/`updatePoints`; demo
  Premium toggle and signed-out guards.
- `test/habit_service_test.dart`: signed-out no-ops; habit creation and
  `Timestamp` persistence; 3-habit free / 10-habit premium limits; realtime
  ordering and document-id mapping; update/delete; transactional daily
  completion (streak, single completion per day, +10 points once, missing-habit
  no-op).

Locally, `flutter pub get --enforce-lockfile` verifies `pubspec.lock` is in
sync without changing it.

CI (`.github/workflows/ci.yml` at the repository root) runs `flutter pub get`,
`flutter analyze`, `flutter test`, and `flutter build web --release` on Flutter
3.38.9.

## License

MIT - see [../LICENSE](../LICENSE).
