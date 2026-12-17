# Habit Tracker - Project Summary

A Flutter + Firebase habit tracker. This summary describes what is actually
implemented in the repository; setup steps are in [SETUP.md](SETUP.md).

## Purpose

Track daily habits with streaks, completion points, and a motivational quote.
Built as a portfolio application demonstrating Flutter UI, Firebase Auth,
Cloud Firestore, Provider, local persistence, and widget/unit testing.

## Features

| Area | Implementation |
| --- | --- |
| Authentication | Email/password sign-up and login, Google sign-in, sign out. Shared validators, password visibility toggles, autofill hints, trimmed name/email, and disabled actions while requests are pending. `AuthService` provisions a `users/{uid}` document when one does not exist and rolls back the auth user (best effort) if sign-up provisioning fails. |
| Habits | Create (title + optional description) and edit existing habits; delete with confirmation. Habit ideas prefill the creation form (create mode only). Editing preserves completed dates, streak, and creation time. Free plan limit: 3 habits. |
| Completion | Once per day per habit via a Firestore transaction that returns `bool`; awards 10 points, stores a `Timestamp` in `completedDates`, and updates `currentStreak`. Only a recorded completion opens the celebration. |
| Streaks | Consecutive days ending today, or ending yesterday when today is not yet complete. Normalised calendar days, de-duplicated; future dates ignored. Recalculated on every read so stored values cannot go stale. Tiered, theme-aware colors. |
| Realtime UI | `HabitService.getHabits()` returns a Firestore stream ordered by `createdAt` descending. `HomeScreen` caches the stream and shows loading / error-with-retry / empty / list states, plus a profile error banner with retry. |
| Profile | Name, email, points, plan label/habit limit, sign out, and display-name editing in a validated dialog (non-blank, 50-character cap). Shows a Premium chip for premium profiles. |
| Appearance | System / Light / Dark Material 3 themes seeded from `Colors.blue`, with theme-aware colors across screens and widgets. `ThemeController` persists the choice locally via `shared_preferences` (`theme_mode`). |
| Premium (demo) | Sets `isPremium: true` and `maxHabits: 10` directly in Firestore. No payment integration. |
| Quotes | `QuoteService` loads `assets/quotes.json` (JSON array), skips malformed/blank entries, and falls back to built-in quotes. Completion dialog shows the quote, +10 points, and a 3-second confetti blast. |

## Architecture

```text
main.dart
  ├─ firebaseConfigError() validates compile-time defines
  ├─ Firebase init (explicit options or platform config files)
  ├─ ConfigurationErrorApp (setup-required screen) if config/init fails
  └─ MultiProvider -> AuthService + ThemeController
       └─ Consumer<ThemeController> -> MaterialApp(theme, darkTheme, themeMode)
            └─ _AuthGate (FutureBuilder) -> LoginScreen | HomeScreen

LoginScreen / SignupScreen ──> AuthService ──> Firebase Auth + users/{uid}
  (optional homeBuilder for tests)

HomeScreen(habitService?, quoteService?)
  ├─ Profile error/retry banner, PremiumBanner
  ├─ StreamBuilder<List<Habit>> ──> HabitCard(habitService, onEdit, ...)
  │       ├─ complete -> HabitService.completeHabit -> bool
  │       ├─ delete   -> HabitService.deleteHabit (confirm dialog)
  │       └─ edit     -> HabitCreationScreen(habit: ...)
  ├─ QuotePopup (QuoteService + confetti)
  ├─ HabitCreationScreen -> createHabit / updateHabit (limit 3/10)
  ├─ PremiumScreen -> AuthService.updatePremiumStatus(true)
  └─ ProfileScreen -> getCurrentUserData / updateUserData / updatePremiumStatus
        └─ Appearance -> ThemeController.setMode -> shared_preferences
```

### Key files

- `lib/main.dart` - Firebase bootstrapping, `MultiProvider` with `AuthService`
  and `ThemeController`, `MaterialApp` theme wiring, auth gate.
- `lib/firebase_config.dart` - `firebaseConfigError` and
  `googleSignInConfigError` compile-time configuration validation.
- `lib/models/habit.dart` - `Habit` model, `toMap`/`fromMap`
  (`Timestamp` <-> `DateTime`), `isCompletedToday`, `calculateStreak`,
  `copyWith`.
- `lib/models/user.dart` - `UserModel` with defaults (points 0, free plan,
  maxHabits 3), `toMap`/`fromMap`, `copyWith`.
- `lib/models/quote.dart` - `Quote` value type.
- `lib/services/auth_service.dart` - auth flows, user-facing error mapping,
  user profile loading/creation, best-effort sign-up rollback, merge-based
  `updateUserData`, points increment, demo premium update, and profile-read
  errors that reach the UI for retry handling.
- `lib/services/habit_service.dart` - habit CRUD, limit enforcement,
  transactional daily completion (`Future<bool>`) and points.
- `lib/services/quote_service.dart` - injectable asset loader/`Random`, typed
  JSON parsing, malformed/blank filtering, fallback quotes.
- `lib/theme/app_theme.dart` - light/dark Material 3 themes.
- `lib/theme/theme_controller.dart` - persisted `ThemeMode` with safe restore,
  explicit-selection precedence, invalid-value fallback, and error tolerance.
- `lib/utils/validators.dart` - shared validators and user-facing messages.
- `lib/screens/` - login, signup, home, habit creation/edit (`habit` param),
  premium, profile.
- `lib/widgets/` - `ConfigurationErrorApp`, `HabitCard`, `PasswordField`,
  `PremiumBanner`, `QuotePopup`, `StreakCounter`.
- `lib/exceptions/` - `AuthException`, `HabitLimitException`.
- `test/` - 15 test files + `support/fakes.dart` (mock services, sample
  models, `buildTestApp`, `ScreenLauncher`).

## Data model

```text
users/{userId}
  id, email, displayName, points, isPremium, maxHabits

users/{userId}/habits/{habitId}
  id, title, description, createdAt (Timestamp),
  completedDates (Timestamp[]), currentStreak
```

Firestore rules must be nested under `/users/{userId}` to cover the `habits`
subcollection; see [SETUP.md](SETUP.md#firestore-security-rules).

## Design decisions

- **Habit dates are stored as Firestore `Timestamp`s** and parsed from either
  `Timestamp` or `DateTime`, avoiding platform-specific date codec differences.
- **Streaks are derived from `completedDates`**, not incremented blindly. This
  fixes an earlier off-by-one bug where a single completion yesterday produced
  a streak of 2.
- **Completion is a transaction returning `bool`.** `HabitService.completeHabit`
  re-checks the stored habit, uses `FieldValue.arrayUnion` +
  `FieldValue.increment(10)`, and returns `false` when signed out, the habit is
  missing, or today is already complete. `HabitCard` only shows the quote popup
  when it gets `true`; errors surface as snackbars and buttons re-enable.
- **Service injection for tests.** Screens accept optional services
  (`HomeScreen({habitService, quoteService})`, `HabitCard({habitService})`,
  `HabitCreationScreen({habitService, habit})`), `QuoteService` accepts
  `assetLoader`/`random`, and login/sign-up accept a `homeBuilder`. Production
  code still defaults to the real services.
- **Shared validators and consistent forms.** Email/password/name/habit-title
  rules live in `lib/utils/validators.dart`; password fields share
  `PasswordField`; forms trim non-password inputs and disable actions while a
  request is in flight.
- **Auth/provisioning resilience.** `signUp` rolls back a newly created auth
  user if profile provisioning fails without masking the original friendly
  error; `updateUserData` writes with `SetOptions(merge: true)`;
  `getCurrentUserData` rethrows so Home/Profile can show error states with
  retry.
- **Theme is local state.** `ThemeController` restores `theme_mode` from
  `shared_preferences`, ignores late restores after an explicit selection,
  falls back to `ThemeMode.system` for invalid values, tolerates loader/write
  failures, and never notifies after disposal.
- **Honest demo Premium.** Pricing copy, free trials, and unimplemented feature
  lists were removed from the Premium screen and banner; the UI states the real
  limit change (3 -> 10) and that no payment is processed.
- **Firebase configuration is validated before initialization.**
  `firebaseConfigError` requires the five web keys (including the auth domain),
  allows zero defines on native for platform config files, and rejects partial
  define sets. Failures render `ConfigurationErrorApp` with the reason.
  `googleSignInConfigError` guards missing web `GOOGLE_WEB_CLIENT_ID`, which is
  supplied via `--dart-define=GOOGLE_WEB_CLIENT_ID=...` when needed.

## Quality checks

- `flutter pub get --enforce-lockfile` verifies `pubspec.lock` is in sync.
- `dart format --output=none --set-exit-if-changed lib test` reports no changes.
- `flutter analyze` (strict casts/inference/raw types plus extra lints) reports
  no issues.
- `flutter test` runs 155 tests across 15 files with no Firebase project or
  network access, using `fake_cloud_firestore`, `firebase_auth_mocks`,
  `mocktail`, and `shared_preferences` mock values.
- `flutter test --coverage` measured 97.07% line coverage over the exercised
  `lib/` files (1261/1299 lines); `lib/main.dart` is not loaded by tests and is
  excluded from that figure.
- `flutter build web --release` succeeds.
- `.github/workflows/ci.yml` is configured to run `flutter pub get`,
  `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`,
  `flutter test`, and `flutter build web --release` on Flutter 3.38.9.

## Limitations and non-goals

- No payment/billing integration; Premium is a one-way client-side demo.
- Points, limits, and premium status are client-enforced; rules only enforce
  ownership. Production use needs server-side validation (Cloud Functions or
  stricter rules).
- No local reminders/notifications, advanced statistics, password-reset flow,
  or offline-first sync beyond the Firebase SDK caches.
- Profile editing is limited to the display name. Appearance is stored locally
  per device and not synced to the Firestore profile.
- Android/iOS native builds require user-supplied Firebase files and are not
  built in CI; desktop platform folders are template-only and unsupported.
- Runtime dependencies in `pubspec.yaml` are limited to packages used in the
  app (`firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`,
  `provider`, `confetti`, `shared_preferences`). Unused packages
  (`flutter_local_notifications`, `intl`, `in_app_purchase`, `cupertino_icons`)
  were removed. Test-only packages (`fake_cloud_firestore`,
  `firebase_auth_mocks`, `mocktail`) are under `dev_dependencies` and are not
  part of the app bundle.

## License

MIT - see [../LICENSE](../LICENSE).
