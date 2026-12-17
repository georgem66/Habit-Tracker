import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/quote.dart';
import 'package:habit_tracker/widgets/habit_card.dart';
import 'package:habit_tracker/widgets/premium_banner.dart';
import 'package:habit_tracker/widgets/quote_popup.dart';
import 'package:habit_tracker/widgets/streak_counter.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(sampleHabit());
    registerFallbackValue(sampleUser());
  });

  group('StreakCounter', () {
    testWidgets('renders singular and plural streak labels', (tester) async {
      await tester.pumpWidget(
        buildTestApp(home: const Scaffold(body: StreakCounter(streak: 1))),
      );
      expect(find.text('1 day streak'), findsOneWidget);

      await tester.pumpWidget(
        buildTestApp(home: const Scaffold(body: StreakCounter(streak: 3))),
      );
      expect(find.text('3 days streak'), findsOneWidget);
    });

    testWidgets('uses a distinct accessible color per streak tier', (
      tester,
    ) async {
      final tiers = <int, Color>{
        1: Colors.grey.shade700,
        3: Colors.green.shade800,
        7: Colors.blue.shade700,
        14: const Color(0xFFB45309),
        30: Colors.purple.shade700,
      };

      for (final entry in tiers.entries) {
        await tester.pumpWidget(
          buildTestApp(
            home: Scaffold(body: StreakCounter(streak: entry.key)),
          ),
        );
        final icon = tester.widget<Icon>(
          find.byIcon(Icons.local_fire_department),
        );
        expect(icon.color, entry.value, reason: 'streak ${entry.key}');
      }
    });

    testWidgets('lightens streak tier colors in dark mode', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: StreakCounter(streak: 30)),
        ),
      );

      final icon = tester.widget<Icon>(
        find.byIcon(Icons.local_fire_department),
      );
      expect(icon.color, Colors.purple.shade200);
    });
  });

  group('PremiumBanner', () {
    testWidgets('renders upgrade copy and forwards taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(body: PremiumBanner(onTap: () => taps++)),
        ),
      );

      expect(find.text('Want more than 3 habits?'), findsOneWidget);
      expect(find.text('Premium unlocks up to 10 habits.'), findsOneWidget);

      await tester.tap(find.byType(InkWell));
      await tester.pump();

      expect(taps, 1);
    });
  });

  group('QuotePopup', () {
    Future<void> openPopup(WidgetTester tester, Quote quote) async {
      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  unawaited(
                    showDialog<void>(
                      context: context,
                      builder: (_) => QuotePopup(quote: quote),
                    ),
                  );
                },
                child: const Text('Show quote'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show quote'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> closePopup(WidgetTester tester) async {
      await tester.tap(find.text('Awesome!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('shows the quote, author, and awarded points', (tester) async {
      await openPopup(tester, sampleQuote());

      expect(find.text('Great Job!'), findsOneWidget);
      expect(find.text('+10 points'), findsOneWidget);
      expect(find.text('"Keep going."'), findsOneWidget);
      expect(find.text('- Ada'), findsOneWidget);

      await closePopup(tester);

      expect(find.text('Great Job!'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('honors custom points and hides a missing author', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(
          home: const Scaffold(
            body: QuotePopup(quote: Quote(text: 'Solo quote'), points: 25),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('+25 points'), findsOneWidget);
      expect(find.textContaining('- '), findsNothing);
      expect(find.text('"Solo quote"'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('HabitCard', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      required Habit habit,
      required MockHabitService habitService,
      VoidCallback? onCompleted,
      VoidCallback? onDeleted,
      VoidCallback? onEdit,
    }) async {
      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: HabitCard(
              habit: habit,
              habitService: habitService,
              onCompleted: onCompleted ?? () {},
              onDeleted: onDeleted ?? () {},
              onEdit: onEdit,
            ),
          ),
        ),
      );
    }

    testWidgets('completes once and disables the button while busy', (
      tester,
    ) async {
      final habitService = MockHabitService();
      final completer = Completer<bool>();
      when(
        () => habitService.completeHabit(any()),
      ).thenAnswer((_) => completer.future);
      var completedCount = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(currentStreak: 4),
        habitService: habitService,
        onCompleted: () => completedCount++,
      );

      expect(find.text('Read 20 pages'), findsOneWidget);
      expect(find.text('Daily reading'), findsOneWidget);
      expect(find.text('4 days streak'), findsOneWidget);

      await tester.tap(find.text('Mark as Complete'));
      await tester.pump();

      final busyButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Mark as Complete'),
      );
      expect(busyButton.onPressed, isNull);
      expect(completedCount, 0);

      await tester.tap(find.text('Mark as Complete'));
      await tester.pump();
      verify(() => habitService.completeHabit(any())).called(1);

      completer.complete(true);
      await tester.pump();
      await tester.pump();

      expect(completedCount, 1);
    });

    testWidgets('does not celebrate when no completion was recorded', (
      tester,
    ) async {
      final habitService = MockHabitService();
      when(
        () => habitService.completeHabit(any()),
      ).thenAnswer((_) async => false);
      var completedCount = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onCompleted: () => completedCount++,
      );

      await tester.tap(find.text('Mark as Complete'));
      await tester.pump();
      await tester.pump();

      expect(completedCount, 0);
      expect(find.byType(SnackBar), findsNothing);
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Mark as Complete'),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('shows a snackbar and does not celebrate on failure', (
      tester,
    ) async {
      final habitService = MockHabitService();
      when(
        () => habitService.completeHabit(any()),
      ).thenThrow(Exception('offline'));
      var completedCount = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onCompleted: () => completedCount++,
      );

      await tester.tap(find.text('Mark as Complete'));
      await tester.pump();
      await tester.pump();

      expect(completedCount, 0);
      expect(
        find.text('Could not complete the habit. Please try again.'),
        findsOneWidget,
      );
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Mark as Complete'),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('disables the action for habits completed today', (
      tester,
    ) async {
      final habitService = MockHabitService();
      await pumpCard(
        tester,
        habit: sampleHabit(completedDates: [DateTime.now()]),
        habitService: habitService,
      );

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Completed Today'),
      );
      expect(button.onPressed, isNull);
      verifyNever(() => habitService.completeHabit(any()));
    });

    testWidgets('hides edit until provided and invokes the callback', (
      tester,
    ) async {
      final habitService = MockHabitService();
      await pumpCard(tester, habit: sampleHabit(), habitService: habitService);
      expect(find.byTooltip('Edit habit'), findsNothing);

      var edits = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onEdit: () => edits++,
      );
      await tester.tap(find.byTooltip('Edit habit'));
      await tester.pump();

      expect(edits, 1);
    });

    testWidgets('cancels deletion without calling the service', (tester) async {
      final habitService = MockHabitService();
      var deletions = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onDeleted: () => deletions++,
      );

      await tester.tap(find.byTooltip('Delete habit'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Habit'), findsOneWidget);
      expect(
        find.text('Delete "Read 20 pages"? This cannot be undone.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Habit'), findsNothing);
      verifyNever(() => habitService.deleteHabit(any()));
      expect(deletions, 0);
    });

    testWidgets('confirms deletion and notifies the parent', (tester) async {
      final habitService = MockHabitService();
      when(() => habitService.deleteHabit('habit-1')).thenAnswer((_) async {});
      var deletions = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onDeleted: () => deletions++,
      );

      await tester.tap(find.byTooltip('Delete habit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(() => habitService.deleteHabit('habit-1')).called(1);
      expect(deletions, 1);
    });

    testWidgets('shows a snackbar when deletion fails', (tester) async {
      final habitService = MockHabitService();
      when(
        () => habitService.deleteHabit('habit-1'),
      ).thenThrow(Exception('offline'));
      var deletions = 0;
      await pumpCard(
        tester,
        habit: sampleHabit(),
        habitService: habitService,
        onDeleted: () => deletions++,
      );

      await tester.tap(find.byTooltip('Delete habit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(deletions, 0);
      expect(
        find.text('Could not delete the habit. Please try again.'),
        findsOneWidget,
      );
    });
  });
}
