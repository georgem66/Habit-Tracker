# Habit Tracker (Flutter app)

A small Flutter habit tracker using Firebase Authentication and Cloud Firestore.
It is a portfolio project: real authentication and Firestore persistence, plus a
simulated Premium upgrade with no payment processing.

## What the app does

- **Auth**: email/password sign-up and login, Google sign-in, sign out.
  Shared validators enforce email shape, a 6-character minimum password,
  matching confirmation on sign-up, a non-blank display name (max 50 chars),
  and habit titles (max 80 chars). Inputs trim where appropriate (passwords are
  never trimmed), password fields have show/hide toggles, and form actions are
  disabled while a request is in flight. Friendly error messages cover common
  Firebase Auth failures.
- **Account creation safety**: sign-up trims name/email and, if display-name or
  profile writes fail, makes a best-effort rollback (`user.delete()`) so no
  half-provisioned auth account is left behind. The original friendly error is
  still shown even if rollback itself fails.
- **Habits**: create a habit (title + optional description) from the home screen,
  choosing from four built-in suggestions if desired, and edit an existing habit
  from its card. Editing preserves completed dates, streak, and creation time.
  Free accounts are limited to 3 habits.
- **Completion**: mark a habit complete once per calendar day. Each completion
  awards 10 points and updates the habit's streak. `HabitService.completeHabit`
  runs in one Firestore transaction and returns `true` only when a new
  completion was recorded; the card celebrates only in that case and surfaces
  failures with a snackbar.
- **Streaks**: the streak counts consecutive completed days ending today. If
  today is not completed yet but yesterday was, the streak is still counted from
  yesterday. Completed dates are normalised to calendar days, de-duplicated, and
  future dates are ignored. Streak tiers get distinct theme-aware colors.
- **Realtime list**: the home screen listens to Firestore with a stream
  (`users/{uid}/habits` ordered by `createdAt` descending) and shows loading,
  error/retry, empty, and populated states. Profile loading failures show an
  inline retry banner plus an error snackbar; pull-to-refresh reloads the
  profile.
- **Celebration**: completing a habit opens a quote dialog with a short confetti
  animation, the points earned, and a random quote.
- **Quotes**: loaded from `assets/quotes.json` (a JSON array of
  `{"text": "...", "author": "..."}`, author optional) with built-in fallback
  quotes if loading fails. Non-map entries and blank quotes are skipped.
- **Profile**: shows name, email, points, plan/habit limit, and sign out. The
  display name can be edited in a validated dialog; failures keep the previous
  name and show a snackbar.
- **Appearance**: System / Light / Dark Material 3 themes (seed color
  `Colors.blue`) with theme-aware colors across screens and widgets. The
  selection is persisted locally with `shared_preferences` under `theme_mode`
  and restored on launch; an invalid or missing value falls back to System.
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
- **Not included**: local notifications/reminders, advanced statistics,
  offline-first sync beyond what the Firebase SDKs cache, payment integration,
  or password reset flows. Profile editing is limited to the display name
  (email, password, and avatar are not editable). Appearance is stored per
  device and is not synced to the Firestore profile.
- **Platforms.** Android, iOS, and web are the intended targets. Platform
  folders for macOS, Linux, and Windows exist from the Flutter template but are
  not configured for Firebase and are not tested. The CI workflow verifies
  formatting, static analysis, tests, and a web release build only;
  Android/iOS builds require your own Firebase configuration files.

## Tech stack

- Flutter `>=3.27.0`, Dart `>=3.8.0 <4.0.0` (CI workflow pins Flutter 3.38.9)
- `provider` for providing `AuthService` and `ThemeController`
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`
- `confetti` for the completion dialog animation
- `shared_preferences` for the local appearance preference
- `flutter_lints` 2.0.3 plus stricter `analysis_options.yaml` rules
  (`strict-casts`, `strict-inference`, `strict-raw-types`, and extra lints)

Dependencies listed in `pubspec.yaml` are the ones actually imported by the
app; unused packages that were previously listed have been removed and
`pubspec.lock` pruned to match.

## Project structure

```text
habit_tracker/
├── lib/
│   ├── main.dart                     # Firebase init guard, auth gate, providers, theme wiring
│   ├── firebase_config.dart          # Compile-time Firebase/Google config checks
│   ├── exceptions/
│   │   ├── auth_exception.dart       # User-facing auth failure message
│   │   └── habit_limit_exception.dart
│   ├── models/
│   │   ├── habit.dart                # Streak logic, copyWith, Firestore mapping
│   │   ├── quote.dart
│   │   └── user.dart                 # Profile fields + copyWith
│   ├── screens/
│   │   ├── auth/login_screen.dart
│   │   ├── auth/signup_screen.dart
│   │   ├── habit_creation_screen.dart  # Create and edit modes
│   │   ├── home_screen.dart
│   │   ├── premium_screen.dart
│   │   └── profile_screen.dart
│   ├── services/
│   │   ├── auth_service.dart          # Auth + user document provisioning, profile updates
│   │   ├── habit_service.dart         # Habit CRUD, completion transaction, points
│   │   └── quote_service.dart         # Asset loading + fallback
│   ├── theme/
│   │   ├── app_theme.dart             # Light/dark Material 3 themes
│   │   └── theme_controller.dart      # Persisted ThemeMode (shared_preferences)
│   ├── utils/
│   │   └── validators.dart            # Shared form validators
│   └── widgets/
│       ├── configuration_error_app.dart  # Setup-required fallback screen
│       ├── habit_card.dart
│       ├── password_field.dart        # Obscured field with visibility toggle
│       ├── premium_banner.dart
│       ├── quote_popup.dart
│       └── streak_counter.dart
├── assets/
│   └── quotes.json
├── test/
│   ├── support/fakes.dart             # Mock services, samples, buildTestApp, ScreenLauncher
│   ├── models_test.dart               # 12 tests: UserModel, Habit streaks/mapping, Quote
│   ├── validators_test.dart           # 7 tests
│   ├── theme_controller_test.dart     # 10 tests
│   ├── quote_service_test.dart        # 7 tests
│   ├── firebase_config_test.dart
│   ├── configuration_error_app_test.dart
│   ├── auth_service_test.dart         # Auth/profile flows with in-memory fakes
│   ├── habit_service_test.dart        # Habit CRUD/limits/completion with fakes
│   ├── widgets_test.dart              # StreakCounter, PremiumBanner, QuotePopup, HabitCard
│   ├── login_screen_test.dart
│   ├── signup_screen_test.dart
│   ├── home_screen_test.dart
│   ├── habit_creation_screen_test.dart
│   ├── profile_screen_test.dart
│   └── premium_screen_test.dart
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
flutter pub get --enforce-lockfile

# Web (recommended local path): copy and fill firebase_defines.example.json
flutter run -d chrome --dart-define-from-file=firebase_defines.json

# Formatting, static analysis, and tests
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test

# Optional coverage report (coverage/ is gitignored)
flutter test --coverage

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

`flutter test` needs no Firebase project or network access and currently runs
**155 tests across 15 files** (all passing). Service tests use in-memory fakes
(`fake_cloud_firestore`, `firebase_auth_mocks`, and `mocktail`, listed under
`dev_dependencies`); screen/widget tests use mocktail fakes and
`shared_preferences` mock values. `flutter test --coverage` produces a 97.07%
line-coverage report over the exercised `lib/` files (1261/1299 lines);
`lib/main.dart` is not loaded by the tests, so it is not part of that figure.

- `test/models_test.dart`: `UserModel` round-trip/defaults/`copyWith`; `Habit`
  streak rules (today, yesterday grace, gaps, duplicates, future dates, stale
  stored streaks), `copyWith`, and `Timestamp` serialization; `Quote`
  `fromMap`/`toString`.
- `test/validators_test.dart`: email, password, confirm-password, display-name,
  and habit-title rules (including 50/80 character limits).
- `test/theme_controller_test.dart`: encode/decode, restoring a saved mode,
  invalid values falling back to system, explicit selection winning over a slow
  restore, persistence failures, loader failures, and disposal safety.
- `test/quote_service_test.dart`: asset parsing, skipping malformed/blank
  entries, fallback quotes on missing/malformed JSON or loader errors, and
  deterministic random selection through an injected `Random`.
- `test/firebase_config_test.dart`: empty/partial/complete web and native define
  sets, required `FIREBASE_AUTH_DOMAIN` on web, whitespace-only values, and
  `googleSignInConfigError` for web vs native.
- `test/configuration_error_app_test.dart`: setup-required screen guidance and
  error detail.
- `test/auth_service_test.dart`: friendly `FirebaseAuthException` mapping;
  sign-up trimming and profile creation; best-effort rollback when display-name
  update or profile write fails (including rollback failure not masking the
  friendly error); sign-in profile reuse and display-name fallback; profile-read
  error propagation for retry UI; Google cancellation, token forwarding, and
  profile provisioning; sign-out resilience when Google sign-out fails;
  `updateUserData` merge writes and `updatePoints`; demo Premium toggle and
  signed-out guards.
- `test/habit_service_test.dart`: signed-out no-ops (including `false` from
  completion); habit creation and `Timestamp` persistence; 3-habit free /
  10-habit premium limits; realtime ordering and document-id mapping;
  update/delete; transactional daily completion (streak, single completion per
  day, +10 points once, missing-habit `false`).
- `test/widgets_test.dart`: `StreakCounter` labels and tier colors in light and
  dark themes; `PremiumBanner` copy and taps; `QuotePopup` quote/author/points,
  custom points, missing author, and dismissal; `HabitCard` completion states
  (success, `false` no-op, failure snackbar), edit callback, delete
  confirmation/cancel/failure, and completed-today disabling.
- `test/login_screen_test.dart`: validation, password visibility toggle,
  keyboard submission, sign-in success navigation, `AuthException` and generic
  failures, pending-state disabling of email/Google/sign-up actions, Google
  cancellation/success/errors, and navigation to sign-up.
- `test/signup_screen_test.dart`: validation of all four fields, independent
  password toggles, trimming of name/email, error handling, pending-state
  disabling, and returning via the Login link.
- `test/home_screen_test.dart`: loading → profile/habits rendering, premium
  banner visibility, empty state, add-habit guard while profile is loading,
  profile error banner + retry, habits stream error + retry, create flows,
  edit flow with update confirmation, completion → quote popup/points refresh,
  no-op completion, Premium upgrade round-trip, Profile round-trip, and
  pull-to-refresh.
- `test/habit_creation_screen_test.dart`: idea prefilling, validation and
  trimming, free-limit message and recovery, generic create/edit failures, and
  edit mode prefilling/preserving history and streak.
- `test/premium_screen_test.dart`: demo copy, enable flow, failure recovery,
  and duplicate-tap guard.
- `test/profile_screen_test.dart`: loading and profile details (free/premium),
  display-name editing/validation/cancel/unchanged/50-char cap, pending and
  failure states, appearance selection persistence, sign-out success/pending/
  failure, and load error with retry.

Locally, `flutter pub get --enforce-lockfile` verifies `pubspec.lock` is in
sync without changing it.

The CI workflow (`.github/workflows/ci.yml` at the repository root) is
configured to run `flutter pub get`,
`dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`,
`flutter test`, and `flutter build web --release` on Flutter 3.38.9.

## License

MIT - see [../LICENSE](../LICENSE).
