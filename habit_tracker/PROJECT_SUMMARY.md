# Habit Tracker - Project Summary

A Flutter + Firebase habit tracker. This summary describes what is actually
implemented in the repository; setup steps are in [SETUP.md](SETUP.md).

## Purpose

Track daily habits with streaks, completion points, and a motivational quote.
Built as a portfolio application demonstrating Flutter UI, Firebase Auth,
Cloud Firestore, and Provider.

## Features

| Area | Implementation |
| --- | --- |
| Authentication | Email/password sign-up and login, Google sign-in, sign out. `AuthService` provisions a `users/{uid}` document when one does not exist. |
| Habits | Create (title + optional description) and delete with confirmation. Habit ideas prefill the creation form. Free plan limit: 3 habits. |
| Completion | Once per day per habit; awards 10 points to the user's profile; stores a `Timestamp` in `completedDates` and updates `currentStreak`. |
| Streaks | Consecutive days ending today, or ending yesterday when today is not yet complete. Normalised calendar days, de-duplicated; future dates ignored. Recalculated on every read so stored values cannot go stale. |
| Realtime UI | `HabitService.getHabits()` returns a Firestore stream ordered by `createdAt` descending. `HomeScreen` caches the stream and shows loading / error-with-retry / empty / list states. |
| Profile | Name, email, points, plan label/habit limit, sign out. |
| Premium (demo) | Sets `isPremium: true` and `maxHabits: 10` directly in Firestore. No payment integration. |
| Quotes | `QuoteService` loads `assets/quotes.json` (JSON array) and falls back to built-in quotes. Completion dialog shows the quote, +10 points, and a 3-second confetti blast. |

## Architecture

```text
main.dart
  ├─ firebaseConfigError() validates compile-time defines
  ├─ Firebase init (explicit options or platform config files)
  ├─ ConfigurationErrorApp (setup-required screen) if config/init fails
  └─ MultiProvider -> AuthService
       └─ _AuthGate (FutureBuilder) -> LoginScreen | HomeScreen

LoginScreen / SignupScreen ──> AuthService ──> Firebase Auth + users/{uid}

HomeScreen
  ├─ Profile reload/retry banner, PremiumBanner
  ├─ StreamBuilder<List<Habit>> ──> HabitCard (complete/delete)
  │       └─ HabitService ──> users/{uid}/habits + user points
  ├─ QuotePopup (QuoteService + confetti)
  ├─ HabitCreationScreen -> HabitService.createHabit (limit 3/10)
  ├─ PremiumScreen -> AuthService.updatePremiumStatus(true)
  └─ ProfileScreen -> sign out
```

### Key files

- `lib/main.dart` - Firebase bootstrapping, `MaterialApp` theme, auth gate.
- `lib/firebase_config.dart` - `firebaseConfigError` and
  `googleSignInConfigError` compile-time configuration validation.
- `lib/models/habit.dart` - `Habit` model, `toMap`/`fromMap`
  (`Timestamp` <-> `DateTime`), `isCompletedToday`, `calculateStreak`.
- `lib/models/user.dart` - `UserModel` with defaults (points 0, free plan,
  maxHabits 3), `toMap`/`fromMap`, `copyWith`.
- `lib/models/quote.dart` - `Quote` value type.
- `lib/services/auth_service.dart` - auth flows, user-facing error mapping,
  user profile loading/creation, points increment, demo premium update.
- `lib/services/habit_service.dart` - habit CRUD, limit enforcement,
  transactional daily completion and points.
- `lib/services/quote_service.dart` - asset loading and fallback.
- `lib/screens/` - login, signup, home, habit creation, premium, profile.
- `lib/widgets/` - `ConfigurationErrorApp`, `HabitCard`, `StreakCounter`,
  `QuotePopup`, `PremiumBanner`. The home screen previously contained
  duplicate widget classes; those were removed in favour of these files.
- `lib/exceptions/` - `AuthException`, `HabitLimitException`.
- `test/` - model/streak/widget tests (`widget_test.dart`), config and
  setup-screen tests (`firebase_config_test.dart`,
  `configuration_error_app_test.dart`), and service tests with in-memory
  Firebase fakes (`auth_service_test.dart`, `habit_service_test.dart`).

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
- **Service errors propagate.** `HabitService.completeHabit` lets Firestore
  failures reach the UI (shown as a snackbar) instead of silently showing a
  success dialog. `HabitCard` disables the action while a request is in flight.
  Completion is written in one Firestore transaction that re-checks the habit
  and uses `FieldValue.arrayUnion` + `FieldValue.increment(10)`, so a repeated
  tap or second device cannot double-award points for the same day.
- **No duplicate widget definitions.** `HomeScreen` uses the shared widget
  files rather than private copies.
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
- `flutter analyze` with `flutter_lints` 2.0.3 reports no issues.
- `flutter test` runs 57 tests with no Firebase project or network access:
  models/streaks/quotes/widgets, Firebase/Google config validation, the
  setup-required screen, auth/profile flows with `fake_cloud_firestore` +
  `firebase_auth_mocks` + `mocktail`, and habit CRUD/limits/transactional
  completion.
- `flutter build web --release` succeeds.
- Same commands run in GitHub Actions with Flutter 3.38.9.

## Limitations and non-goals

- No payment/billing integration; Premium is a one-way client-side demo.
- Points, limits, and premium status are client-enforced; rules only enforce
  ownership. Production use needs server-side validation (Cloud Functions or
  stricter rules).
- No reminders/notifications, dark theme, statistics, habit editing screen, or
  profile editing.
- Android/iOS native builds require user-supplied Firebase files and are not
  built in CI; desktop platform folders are template-only and unsupported.
- Runtime dependencies in `pubspec.yaml` are limited to packages used in the
  app (`shared_preferences`, `flutter_local_notifications`, `intl`,
  `in_app_purchase`, and `cupertino_icons` were unused and removed). Test-only
  packages (`fake_cloud_firestore`, `firebase_auth_mocks`, `mocktail`) are
  under `dev_dependencies` and are not part of the app bundle.

## License

MIT - see [../LICENSE](../LICENSE).
