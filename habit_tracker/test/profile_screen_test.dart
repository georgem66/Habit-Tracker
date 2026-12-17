import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/screens/profile_screen.dart';
import 'package:habit_tracker/theme/theme_controller.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockAuthService authService;
  late SharedPreferences prefs;
  late ThemeController themeController;

  setUp(() async {
    authService = MockAuthService();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    themeController = ThemeController(preferences: prefs);
  });

  tearDown(() {
    themeController.dispose();
  });

  Widget buildProfile() {
    return buildTestApp(
      authService: authService,
      themeController: themeController,
      home: const ProfileScreen(),
    );
  }

  Future<void> openEditDialog(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Edit display name'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Display Name'), findsOneWidget);
  }

  Finder dialogField() {
    return find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
  }

  testWidgets('shows a spinner and then the free profile details', (
    tester,
  ) async {
    final profile = Completer<UserModel>();
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) => profile.future);

    await tester.pumpWidget(buildProfile());
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    profile.complete(sampleUser());
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(find.text('40 Points'), findsOneWidget);
    expect(find.text('Free plan: 3 habit limit'), findsOneWidget);
    expect(find.text('Premium Member'), findsNothing);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);

    final segmented = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(segmented.selected, {ThemeMode.system});
  });

  testWidgets('shows premium membership details', (tester) async {
    when(() => authService.getCurrentUserData()).thenAnswer(
      (_) async => sampleUser(points: 120, isPremium: true, maxHabits: 10),
    );

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    expect(find.text('120 Points'), findsOneWidget);
    expect(find.text('Premium Member'), findsOneWidget);
    expect(find.text('Habit limit: 10'), findsOneWidget);
    expect(find.text('Free plan: 3 habit limit'), findsNothing);
  });

  testWidgets('edits, trims, and persists the display name', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    when(() => authService.updateUserData(any())).thenAnswer((_) async {});

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();
    await openEditDialog(tester);

    expect(
      tester.widget<TextFormField>(dialogField()).controller?.text,
      'Ada Lovelace',
    );

    await tester.enterText(dialogField(), '  Ada Byron  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final updated =
        verify(() => authService.updateUserData(captureAny())).captured.single
            as UserModel;
    expect(updated.id, 'user-1');
    expect(updated.email, 'ada@example.com');
    expect(updated.displayName, 'Ada Byron');
    expect(updated.points, 40);
    expect(find.text('Display name updated.'), findsOneWidget);
    expect(find.text('Ada Byron'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsNothing);
    expect(find.text('Edit Display Name'), findsNothing);
  });

  testWidgets('validates that the display name is not blank', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();
    await openEditDialog(tester);

    await tester.enterText(dialogField(), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Edit Display Name'), findsOneWidget);
    verifyNever(() => authService.updateUserData(any()));
  });

  testWidgets('caps the display name input at 50 characters', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    when(() => authService.updateUserData(any())).thenAnswer((_) async {});

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();
    await openEditDialog(tester);

    await tester.enterText(dialogField(), 'a' * 51);
    expect(
      tester.widget<TextFormField>(dialogField()).controller?.text.length,
      50,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Display Name'), findsNothing);
    final updated =
        verify(() => authService.updateUserData(captureAny())).captured.single
            as UserModel;
    expect(updated.displayName.length, 50);
    expect(find.text('Display name updated.'), findsOneWidget);
  });

  testWidgets('cancel and unchanged saves skip the service', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    await openEditDialog(tester);
    await tester.enterText(dialogField(), 'Different Name');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Display Name'), findsNothing);
    verifyNever(() => authService.updateUserData(any()));
    expect(find.text('Ada Lovelace'), findsOneWidget);

    await openEditDialog(tester);
    await tester.enterText(dialogField(), '  Ada Lovelace  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    verifyNever(() => authService.updateUserData(any()));
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });

  testWidgets('shows a snackbar and keeps the old name when saving fails', (
    tester,
  ) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    when(
      () => authService.updateUserData(any()),
    ).thenThrow(Exception('offline'));

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();
    await openEditDialog(tester);

    await tester.enterText(dialogField(), 'Ada Byron');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not update your name. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('Ada Byron'), findsNothing);
    final editButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Edit display name'),
        matching: find.byType(IconButton),
      ),
    );
    expect(editButton.onPressed, isNotNull);
  });

  testWidgets('disables editing while the name is being saved', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    final completer = Completer<void>();
    when(
      () => authService.updateUserData(any()),
    ).thenAnswer((_) => completer.future);

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();
    await openEditDialog(tester);

    await tester.enterText(dialogField(), 'Ada Byron');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final editButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Edit display name'),
        matching: find.byType(IconButton),
      ),
    );
    expect(editButton.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Display name updated.'), findsOneWidget);
    expect(find.text('Ada Byron'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('changes and persists the appearance mode', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(themeController.mode, ThemeMode.dark);
    expect(prefs.getString(ThemeController.themeModeKey), 'dark');
    expect(
      tester
          .widget<SegmentedButton<ThemeMode>>(
            find.byType(SegmentedButton<ThemeMode>),
          )
          .selected,
      {ThemeMode.dark},
    );

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(themeController.mode, ThemeMode.light);
    expect(prefs.getString(ThemeController.themeModeKey), 'light');

    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(themeController.mode, ThemeMode.system);
    expect(prefs.getString(ThemeController.themeModeKey), 'system');
  });

  testWidgets('signs out and replaces the stack with the login screen', (
    tester,
  ) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    when(() => authService.signOut()).thenAnswer((_) async {});

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    verify(() => authService.signOut()).called(1);
    expect(find.text('Habit Tracker'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
  });

  testWidgets('shows progress and blocks duplicate sign-out taps', (
    tester,
  ) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    final completer = Completer<void>();
    when(() => authService.signOut()).thenAnswer((_) => completer.future);

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Out'));
    await tester.pump();

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    verify(() => authService.signOut()).called(1);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text('Habit Tracker'), findsOneWidget);
  });

  testWidgets('shows an error and re-enables sign out on failure', (
    tester,
  ) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
    when(() => authService.signOut()).thenThrow(Exception('offline'));

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    expect(find.text('Could not sign out. Please try again.'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('shows an empty state and retries loading the profile', (
    tester,
  ) async {
    var calls = 0;
    when(() => authService.getCurrentUserData()).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw Exception('offline');
      }
      return sampleUser();
    });

    await tester.pumpWidget(buildProfile());
    await tester.pumpAndSettle();

    expect(find.text('User data not available'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('User data not available'), findsNothing);
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });
}
