import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/screens/habit_creation_screen.dart';
import 'package:habit_tracker/screens/home_screen.dart';
import 'package:habit_tracker/theme/theme_controller.dart';
import 'package:habit_tracker/widgets/premium_banner.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockAuthService authService;
  late MockHabitService habitService;
  late MockQuoteService quoteService;
  late ThemeController themeController;

  setUp(() async {
    authService = MockAuthService();
    habitService = MockHabitService();
    quoteService = MockQuoteService();

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    themeController = ThemeController(preferences: prefs);

    when(() => quoteService.loadQuotes()).thenAnswer((_) async {});
    when(() => quoteService.getRandomQuote()).thenReturn(sampleQuote());
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value(const <Habit>[]));
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser());
  });

  tearDown(() {
    themeController.dispose();
  });

  Widget buildHome() {
    return buildTestApp(
      authService: authService,
      themeController: themeController,
      home: HomeScreen(habitService: habitService, quoteService: quoteService),
    );
  }

  Future<void> openAddHabit(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Add habit'));
    await tester.pumpAndSettle();
    expect(find.text('Create New Habit'), findsOneWidget);
  }

  testWidgets('shows a spinner, then profile points, banner, and habits', (
    tester,
  ) async {
    final profile = Completer<UserModel>();
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) => profile.future);
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value([sampleHabit()]));

    await tester.pumpWidget(buildHome());
    await tester.pump();

    expect(find.text('My Habits'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    verify(() => quoteService.loadQuotes()).called(1);

    profile.complete(sampleUser());
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('40'), findsOneWidget);
    expect(find.bySemanticsLabel('40 points'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(find.text('Want more than 3 habits?'), findsOneWidget);
    expect(find.text('Read 20 pages'), findsOneWidget);
    expect(find.text('Daily reading'), findsOneWidget);
  });

  testWidgets('hides the premium banner for premium users', (tester) async {
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) async => sampleUser(isPremium: true, maxHabits: 10));

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    expect(find.byType(PremiumBanner), findsNothing);
    expect(find.text('Want more than 3 habits?'), findsNothing);
  });

  testWidgets('shows the empty state when there are no habits', (tester) async {
    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    expect(find.text('No habits yet'), findsOneWidget);
    expect(find.text('Tap the + button to add a new habit'), findsOneWidget);
    expect(find.text('Add Your First Habit'), findsOneWidget);
  });

  testWidgets('blocks adding a habit until the profile has loaded', (
    tester,
  ) async {
    final profile = Completer<UserModel>();
    when(
      () => authService.getCurrentUserData(),
    ).thenAnswer((_) => profile.future);

    await tester.pumpWidget(buildHome());
    await tester.pump();

    await tester.tap(find.byTooltip('Add habit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Your profile is still loading. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Create New Habit'), findsNothing);

    profile.complete(sampleUser());
    await tester.pumpAndSettle();
  });

  testWidgets('shows an error banner and retries loading the profile', (
    tester,
  ) async {
    var calls = 0;
    when(() => authService.getCurrentUserData()).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        throw Exception('offline');
      }
      return sampleUser(points: 55);
    });

    await tester.pumpWidget(buildHome());
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Could not load your profile.'), findsOneWidget);
    expect(
      find.text(
        'Could not load your profile. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      isNotNull,
    );
    expect(find.text('Want more than 3 habits?'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Could not load your profile.'), findsNothing);
    expect(find.text('55'), findsOneWidget);
    expect(find.text('Want more than 3 habits?'), findsOneWidget);
  });

  testWidgets('shows a habits error and retries the stream', (tester) async {
    var calls = 0;
    when(() => habitService.getHabits()).thenAnswer((_) {
      calls++;
      if (calls == 1) {
        return Stream<List<Habit>>.error(Exception('offline'));
      }
      return Stream<List<Habit>>.value([sampleHabit(title: 'Meditate')]);
    });

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    expect(find.text('Error loading habits'), findsOneWidget);
    expect(
      find.text('Check your connection and Firestore security rules.'),
      findsOneWidget,
    );
    expect(find.text('Meditate'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Error loading habits'), findsNothing);
    expect(find.text('Meditate'), findsOneWidget);
  });

  testWidgets('creates a habit from the FAB and reloads the profile', (
    tester,
  ) async {
    when(
      () => habitService.createHabit(any(), any()),
    ).thenAnswer((_) async => sampleHabit(title: 'Stretch'));

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();
    await openAddHabit(tester);

    expect(
      find.text('You can track up to 3 habits on your current plan.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Stretch');
    await tester.enterText(find.byType(TextFormField).at(1), 'Every morning');
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    verify(
      () => habitService.createHabit('Stretch', 'Every morning'),
    ).called(1);
    verify(() => authService.getCurrentUserData()).called(2);
    expect(find.text('My Habits'), findsOneWidget);
    expect(find.text('Create New Habit'), findsNothing);
  });

  testWidgets('creates a habit from the empty state action', (tester) async {
    when(
      () => habitService.createHabit(any(), any()),
    ).thenAnswer((_) async => sampleHabit(title: 'Journal'));

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Your First Habit'));
    await tester.pumpAndSettle();
    expect(find.byType(HabitCreationScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Journal');
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    verify(() => habitService.createHabit('Journal', '')).called(1);
    verify(() => authService.getCurrentUserData()).called(2);
    expect(find.text('No habits yet'), findsOneWidget);
  });

  testWidgets('edits a habit and confirms the update', (tester) async {
    final habit = sampleHabit(
      currentStreak: 4,
      completedDates: [DateTime.now()],
    );
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value([habit]));
    when(() => habitService.updateHabit(any())).thenAnswer((_) async {});

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit habit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Habit'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.text('Need ideas? Tap one to fill the form:'), findsNothing);

    await tester.enterText(find.byType(TextFormField).at(0), 'Read 30 pages');
    await tester.enterText(find.byType(TextFormField).at(1), 'Evening reading');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    final updated =
        verify(() => habitService.updateHabit(captureAny())).captured.single
            as Habit;
    expect(updated.id, habit.id);
    expect(updated.title, 'Read 30 pages');
    expect(updated.description, 'Evening reading');
    expect(updated.completedDates, habit.completedDates);
    expect(updated.currentStreak, 4);
    expect(find.text('Habit updated.'), findsOneWidget);
    expect(find.text('My Habits'), findsOneWidget);
  });

  testWidgets('completing a habit opens the quote popup and refreshes points', (
    tester,
  ) async {
    var profileCalls = 0;
    when(() => authService.getCurrentUserData()).thenAnswer((_) async {
      profileCalls++;
      return sampleUser(points: profileCalls == 1 ? 40 : 50);
    });
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value([sampleHabit()]));
    when(() => habitService.completeHabit(any())).thenAnswer((_) async => true);
    when(() => quoteService.getRandomQuote()).thenReturn(sampleQuote());

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();
    expect(find.text('40'), findsOneWidget);

    await tester.tap(find.text('Mark as Complete'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    verify(() => habitService.completeHabit(any())).called(1);
    verify(() => quoteService.getRandomQuote()).called(1);
    expect(find.text('Great Job!'), findsOneWidget);
    expect(find.text('"Keep going."'), findsOneWidget);
    expect(find.text('- Ada'), findsOneWidget);
    expect(profileCalls, 2);
    expect(find.text('50'), findsOneWidget);

    await tester.tap(find.text('Awesome!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Great Job!'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('does not open the quote popup when completion is a no-op', (
    tester,
  ) async {
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value([sampleHabit()]));
    when(
      () => habitService.completeHabit(any()),
    ).thenAnswer((_) async => false);

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark as Complete'));
    await tester.pump();
    await tester.pump();

    verify(() => habitService.completeHabit(any())).called(1);
    verifyNever(() => quoteService.getRandomQuote());
    expect(find.text('Great Job!'), findsNothing);
    verify(() => authService.getCurrentUserData()).called(1);
  });

  testWidgets('opens Premium from the banner and reloads after upgrading', (
    tester,
  ) async {
    var profileCalls = 0;
    when(() => authService.getCurrentUserData()).thenAnswer((_) async {
      profileCalls++;
      return sampleUser(
        points: profileCalls == 1 ? 40 : 80,
        isPremium: profileCalls > 1,
        maxHabits: profileCalls > 1 ? 10 : 3,
      );
    });
    when(() => authService.updatePremiumStatus(true)).thenAnswer((_) async {});

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PremiumBanner));
    await tester.pumpAndSettle();

    expect(find.text('Habit Tracker Premium'), findsOneWidget);

    await tester.tap(find.text('Enable Premium (Demo)'));
    await tester.pumpAndSettle();

    verify(() => authService.updatePremiumStatus(true)).called(1);
    expect(profileCalls, 2);
    expect(find.text('My Habits'), findsOneWidget);
    expect(find.byType(PremiumBanner), findsNothing);
    expect(find.text('80'), findsOneWidget);
  });

  testWidgets('opens Profile and reloads user data on return', (tester) async {
    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(find.text('My Habits'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('My Habits'), findsOneWidget);
    // Home load, Profile load, and Home's reload after returning.
    verify(() => authService.getCurrentUserData()).called(3);
  });

  testWidgets('pull to refresh reloads user data', (tester) async {
    when(
      () => habitService.getHabits(),
    ).thenAnswer((_) => Stream<List<Habit>>.value([sampleHabit()]));

    await tester.pumpWidget(buildHome());
    await tester.pumpAndSettle();

    final refresh = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await refresh.onRefresh();
    await tester.pump();

    verify(() => authService.getCurrentUserData()).called(2);
  });
}
