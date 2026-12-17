import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/screens/premium_screen.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockAuthService authService;

  setUp(() {
    authService = MockAuthService();
  });

  Future<void> pumpPremiumScreen(
    WidgetTester tester, {
    required void Function(bool?) onResult,
  }) async {
    await tester.pumpWidget(
      buildTestApp(
        authService: authService,
        home: ScreenLauncher(
          screenBuilder: () => const PremiumScreen(),
          onResult: onResult,
        ),
      ),
    );
    await tester.tap(find.text('Open screen'));
    await tester.pumpAndSettle();
  }

  testWidgets('renders the demo upgrade details and enables premium', (
    tester,
  ) async {
    final results = <bool?>[];
    when(() => authService.updatePremiumStatus(true)).thenAnswer((_) async {});

    await pumpPremiumScreen(tester, onResult: results.add);

    expect(find.text('Premium'), findsOneWidget);
    expect(find.text('Habit Tracker Premium'), findsOneWidget);
    expect(
      find.text(
        'Free accounts can track up to 3 habits. '
        'Premium raises the limit to 10 habits.',
      ),
      findsOneWidget,
    );
    expect(find.text('Up to 10 active habits'), findsOneWidget);
    expect(find.text('Instead of the free limit of 3'), findsOneWidget);
    expect(
      find.textContaining('Demo upgrade: this portfolio project'),
      findsOneWidget,
    );

    await tester.tap(find.text('Enable Premium (Demo)'));
    await tester.pumpAndSettle();

    verify(() => authService.updatePremiumStatus(true)).called(1);
    expect(results, [true]);
    expect(
      find.text('Premium enabled: you can now track up to 10 habits.'),
      findsOneWidget,
    );
    expect(find.text('Habit Tracker Premium'), findsNothing);
  });

  testWidgets('shows an error and re-enables the button on failure', (
    tester,
  ) async {
    final results = <bool?>[];
    when(
      () => authService.updatePremiumStatus(true),
    ).thenThrow(Exception('offline'));

    await pumpPremiumScreen(tester, onResult: results.add);

    await tester.tap(find.text('Enable Premium (Demo)'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not enable Premium. Please try again.'),
      findsOneWidget,
    );
    expect(results, isEmpty);
    expect(find.text('Habit Tracker Premium'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Enable Premium (Demo)'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('guards against duplicate taps while processing', (tester) async {
    final results = <bool?>[];
    final completer = Completer<void>();
    when(
      () => authService.updatePremiumStatus(true),
    ).thenAnswer((_) => completer.future);

    await pumpPremiumScreen(tester, onResult: results.add);

    await tester.tap(find.text('Enable Premium (Demo)'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    verify(() => authService.updatePremiumStatus(true)).called(1);

    completer.complete();
    await tester.pumpAndSettle();

    expect(results, [true]);
    expect(find.text('Habit Tracker Premium'), findsNothing);
  });
}
