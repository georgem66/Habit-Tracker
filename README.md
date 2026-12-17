# Habit Tracker

[![CI](https://github.com/georgem66/Habit-Tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/georgem66/Habit-Tracker/actions/workflows/ci.yml)

A Flutter habit tracking app backed by Firebase Authentication and Cloud Firestore.
Users sign in, create daily habits, mark them complete once per day, earn points,
and build streaks. A quote-and-confetti dialog celebrates each completion.

## Features

- Email/password sign-up and sign-in, plus Google sign-in (Firebase Auth),
  with shared form validation and show/hide password toggles.
- Create habits with a title and optional description, with built-in habit ideas,
  and edit existing habits without losing completion history or streaks.
- Free accounts can track up to 3 habits.
- Mark a habit complete once per day to earn 10 points.
- Automatic streak calculation: consecutive days ending today, or yesterday if
  today has not been completed yet (so an in-progress streak stays alive).
- Real-time habit list from Cloud Firestore, stored under each user's profile.
- Random motivational quote after completing a habit, loaded from
  `habit_tracker/assets/quotes.json` with built-in fallback quotes.
- Profile screen with display-name editing and points/plan details.
- Light, dark, or system appearance, persisted locally with
  `shared_preferences`.
- Demo Premium upgrade that raises the habit limit from 3 to 10.

## Demo Premium (no payments)

The Premium screen is a portfolio demo, not a billing integration. Tapping
**Enable Premium (Demo)** writes `isPremium: true` and `maxHabits: 10` directly
to the user's Firestore profile. No payment is processed, there is no
subscription management or downgrade UI, and the client-side limit can be
bypassed through the Firestore API. See
[`habit_tracker/README.md`](habit_tracker/README.md#limitations) for the full
list of limitations.

## Tech Stack

- Flutter (`>=3.27.0`, Dart `>=3.8.0 <4.0.0`; CI uses Flutter 3.38.9 stable)
- `provider` for dependency injection / state
- `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in`
- `confetti` for the completion celebration animation
- `shared_preferences` for persisting the appearance preference

## Project Structure

```text
.
├── .github/workflows/ci.yml     # Analyze, test, and build web in CI
├── LICENSE                      # MIT
└── habit_tracker/               # Flutter application
    ├── lib/
    │   ├── exceptions/          # AuthException, HabitLimitException
    │   ├── models/              # Habit, Quote, UserModel
    │   ├── screens/             # Login, Signup, Home, Habit creation/edit, Premium, Profile
    │   ├── services/            # AuthService, HabitService, QuoteService
    │   ├── theme/               # AppTheme (Material 3) + ThemeController
    │   ├── utils/               # Shared form validators
    │   ├── widgets/             # ConfigurationErrorApp, HabitCard, StreakCounter, QuotePopup, PremiumBanner, PasswordField
    │   ├── firebase_config.dart # Compile-time Firebase/Google config validation
    │   └── main.dart
    ├── assets/quotes.json
    ├── test/                    # 155 tests: models, validators, theme, services, screens, widgets
    ├── android/ ios/ web/ ...    # Platform projects
    ├── README.md                # App documentation
    ├── SETUP.md                 # Firebase and local setup
    ├── QUICK_START.md           # Short setup checklist
    └── PROJECT_SUMMARY.md       # Architecture summary
```

## Getting Started

Firebase configuration is required before the app can sign users in or read
habits. `main.dart` validates compile-time `FIREBASE_*` defines before
initializing (web requires all five keys including `FIREBASE_AUTH_DOMAIN`;
native may omit all defines to use platform config files, but partial define
sets are rejected). Without valid configuration, the app shows a "Firebase
setup required" screen with the reason or missing keys instead of crashing.

1. Create a Firebase project and enable Email/Password auth, Google auth, and
   Cloud Firestore.
2. Configure credentials for your target platform (web via
   `--dart-define-from-file=firebase_defines.json`, or native config files for
   Android/iOS).
3. Run the app:

```bash
cd habit_tracker
flutter pub get
flutter run -d chrome --dart-define-from-file=firebase_defines.json
```

Full instructions, including Firestore security rules and platform-specific
steps, are in [`habit_tracker/SETUP.md`](habit_tracker/SETUP.md).

## Verification

```bash
cd habit_tracker
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter test --coverage   # optional: writes coverage/lcov.info (gitignored)
flutter build web --release
```

`flutter test` runs 155 tests across 15 files without a Firebase project or
network access; service tests use in-memory `fake_cloud_firestore` /
`firebase_auth_mocks` fakes and `mocktail`, and screen/widget tests use
mocktail fakes with `shared_preferences` mock values. The suite covers models,
validators, the persisted theme controller, quote loading, config validation,
the setup-required screen, auth/profile flows (sign-up rollback, sign-in,
Google cancellation/token forwarding, sign-out resilience, points, demo
Premium), habit flows (CRUD, 3/10 limits, transactional once-per-day completion
and points), and every screen and shared widget. Measured line coverage of the
exercised `lib/` files is 97.07% (1261/1299 lines; `lib/main.dart` is not loaded
by tests). See [`habit_tracker/README.md`](habit_tracker/README.md#testing) for
file-by-file coverage.

The CI workflow in `.github/workflows/ci.yml` is configured to run
`flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`,
`flutter analyze`, `flutter test`, and `flutter build web --release` on pushes
and pull requests targeting `main`.

## Limitations

- No local notifications/reminders, advanced statistics, or offline-first sync
  beyond what the Firebase SDKs cache.
- Profile editing is limited to the display name; email/password changes and
  avatars are not supported. Appearance is stored per device, not per account.
- Premium is a demo toggle with no payment processing.
- Points, streaks, and habit limits are computed/written client-side and backed
  only by owner-scoped Firestore rules, not server-side validation.
- Native Android/iOS builds require your own Firebase config files and are not
  built in CI. Desktop folders exist from the Flutter template but are not
  configured or tested.

## License

MIT - see [LICENSE](LICENSE).
