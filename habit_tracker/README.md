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

- Flutter `>=3.27.0`, Dart `>=3.7.0 <4.0.0` (CI uses Flutter 3.38.9 stable)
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
│   ├── main.dart                     # Firebase init, auth gate, app theme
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
│       ├── habit_card.dart
│       ├── premium_banner.dart
│       ├── quote_popup.dart
│       └── streak_counter.dart
├── assets/
│   ├── images/.gitkeep
│   └── quotes.json
├── test/widget_test.dart              # Model, streak, quote, widget tests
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

On startup, `main.dart` calls `Firebase.initializeApp` with explicit
`FirebaseOptions` when `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
`FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID` are all supplied at
compile time (`--dart-define` or `--dart-define-from-file`). Otherwise it calls
`Firebase.initializeApp()` and relies on native Firebase config files. If
initialisation fails, the app shows a "Firebase setup required" screen instead
of crashing.

## Testing

`test/widget_test.dart` covers:

- `UserModel` round-trip serialization, defaults, and `copyWith`.
- `Habit` streak calculation: today + previous days, yesterday-only grace,
  gaps, duplicates, future dates, and stale-streak recalculation on read.
- `Habit` Firestore serialization (`Timestamp` output, round-trip through
  `toMap`/`fromMap`, accepting both `Timestamp` and `DateTime` on read).
- `Quote.fromMap`/`toString` and `QuoteService` asset loading/fallback.
- `StreakCounter` singular/plural widget labels.

CI (`.github/workflows/ci.yml` at the repository root) runs `flutter pub get`,
`flutter analyze`, `flutter test`, and `flutter build web --release` on Flutter
3.38.9.

## License

MIT - see [../LICENSE](../LICENSE).
