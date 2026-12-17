import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/exceptions/habit_limit_exception.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/screens/habit_creation_screen.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockHabitService habitService;

  setUp(() {
    habitService = MockHabitService();
  });

  Future<void> pumpCreationScreen(
    WidgetTester tester, {
    required HabitCreationScreen screen,
    required void Function(bool?) onResult,
  }) async {
    await tester.pumpWidget(
      buildTestApp(
        home: ScreenLauncher(screenBuilder: () => screen, onResult: onResult),
      ),
    );
    await tester.tap(find.text('Open screen'));
    await tester.pumpAndSettle();
  }

  testWidgets('prefills from an idea and creates the habit', (tester) async {
    final results = <bool?>[];
    when(
      () => habitService.createHabit(any(), any()),
    ).thenAnswer((_) async => sampleHabit());

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(maxHabits: 3, habitService: habitService),
      onResult: results.add,
    );

    expect(find.text('Create New Habit'), findsOneWidget);
    expect(
      find.text('You can track up to 3 habits on your current plan.'),
      findsOneWidget,
    );
    expect(find.text('Need ideas? Tap one to fill the form:'), findsOneWidget);

    await tester.tap(find.text('Read 20 pages'));
    await tester.pump();
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    verify(
      () => habitService.createHabit(
        'Read 20 pages',
        'Daily reading to expand knowledge',
      ),
    ).called(1);
    expect(results, [true]);
  });

  testWidgets('validates the title and trims saved fields', (tester) async {
    final results = <bool?>[];
    when(
      () => habitService.createHabit(any(), any()),
    ).thenAnswer((_) async => sampleHabit(title: 'Meditate'));

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(maxHabits: 5, habitService: habitService),
      onResult: results.add,
    );

    await tester.tap(find.text('Create Habit'));
    await tester.pump();
    expect(find.text('Please enter a title for your habit'), findsOneWidget);
    verifyNever(() => habitService.createHabit(any(), any()));

    await tester.enterText(find.byType(TextFormField).at(0), '   ');
    await tester.tap(find.text('Create Habit'));
    await tester.pump();
    expect(find.text('Please enter a title for your habit'), findsOneWidget);
    verifyNever(() => habitService.createHabit(any(), any()));

    await tester.enterText(find.byType(TextFormField).at(0), '  Meditate  ');
    await tester.enterText(find.byType(TextFormField).at(1), '  Breathe  ');
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    verify(() => habitService.createHabit('Meditate', 'Breathe')).called(1);
    expect(results, [true]);
  });

  testWidgets('shows the friendly habit limit message and recovers', (
    tester,
  ) async {
    final results = <bool?>[];
    when(() => habitService.createHabit(any(), any())).thenThrow(
      const HabitLimitException(
        'Free accounts can track up to 3 habits. '
        'Upgrade to Premium for up to 10.',
      ),
    );

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(maxHabits: 3, habitService: habitService),
      onResult: results.add,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Stretch');
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Free accounts can track up to 3 habits. '
        'Upgrade to Premium for up to 10.',
      ),
      findsOneWidget,
    );
    expect(results, isEmpty);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Create Habit'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('shows a generic create error without leaving the form', (
    tester,
  ) async {
    final results = <bool?>[];
    when(
      () => habitService.createHabit(any(), any()),
    ).thenThrow(Exception('offline'));

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(maxHabits: 3, habitService: habitService),
      onResult: results.add,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Stretch');
    await tester.tap(find.text('Create Habit'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not create the habit. Please try again.'),
      findsOneWidget,
    );
    expect(results, isEmpty);
    expect(find.text('Create New Habit'), findsOneWidget);
  });

  testWidgets('edit mode prefills fields and preserves history on save', (
    tester,
  ) async {
    final results = <bool?>[];
    final existing = sampleHabit(
      title: 'Read',
      completedDates: [DateTime.now()],
      currentStreak: 5,
      createdAt: DateTime(2026, 1, 2),
    );
    when(() => habitService.updateHabit(any())).thenAnswer((_) async {});

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(
        maxHabits: 3,
        habit: existing,
        habitService: habitService,
      ),
      onResult: results.add,
    );

    expect(find.text('Edit Habit'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.text('Need ideas? Tap one to fill the form:'), findsNothing);
    expect(
      find.text(
        'Update the title or description. Your completion history and '
        'streak stay the same.',
      ),
      findsOneWidget,
    );

    final titleField = tester.widget<TextFormField>(
      find.byType(TextFormField).at(0),
    );
    final descriptionField = tester.widget<TextFormField>(
      find.byType(TextFormField).at(1),
    );
    expect(titleField.controller?.text, 'Read');
    expect(descriptionField.controller?.text, 'Daily reading');

    await tester.enterText(find.byType(TextFormField).at(0), 'Read 30 pages');
    await tester.enterText(find.byType(TextFormField).at(1), 'Evening reading');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    final captured =
        verify(() => habitService.updateHabit(captureAny())).captured.single
            as Habit;
    expect(captured.id, existing.id);
    expect(captured.title, 'Read 30 pages');
    expect(captured.description, 'Evening reading');
    expect(captured.createdAt, existing.createdAt);
    expect(captured.completedDates, existing.completedDates);
    expect(captured.currentStreak, 5);
    expect(captured.isCompletedToday(), isTrue);
    expect(results, [true]);
  });

  testWidgets('edit mode validates the title and reports update failures', (
    tester,
  ) async {
    final results = <bool?>[];
    final existing = sampleHabit(title: 'Read');
    when(() => habitService.updateHabit(any())).thenThrow(Exception('offline'));

    await pumpCreationScreen(
      tester,
      screen: HabitCreationScreen(
        maxHabits: 3,
        habit: existing,
        habitService: habitService,
      ),
      onResult: results.add,
    );

    await tester.enterText(find.byType(TextFormField).at(0), '   ');
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    expect(find.text('Please enter a title for your habit'), findsOneWidget);
    verifyNever(() => habitService.updateHabit(any()));

    await tester.enterText(find.byType(TextFormField).at(0), 'Read more');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not update the habit. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Edit Habit'), findsOneWidget);
    expect(results, isEmpty);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Save Changes'),
    );
    expect(button.onPressed, isNotNull);
  });
}
