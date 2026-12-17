import 'dart:async';

import 'package:flutter/material.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/quote.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:habit_tracker/services/habit_service.dart';
import 'package:habit_tracker/services/quote_service.dart';
import 'package:habit_tracker/theme/app_theme.dart';
import 'package:habit_tracker/theme/theme_controller.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockAuthService extends Mock implements AuthService {}

class MockHabitService extends Mock implements HabitService {}

class MockQuoteService extends Mock implements QuoteService {}

UserModel sampleUser({
  String id = 'user-1',
  String email = 'ada@example.com',
  String displayName = 'Ada Lovelace',
  int points = 40,
  bool isPremium = false,
  int maxHabits = 3,
}) {
  return UserModel(
    id: id,
    email: email,
    displayName: displayName,
    points: points,
    isPremium: isPremium,
    maxHabits: maxHabits,
  );
}

Habit sampleHabit({
  String id = 'habit-1',
  String title = 'Read 20 pages',
  String description = 'Daily reading',
  List<DateTime> completedDates = const [],
  int currentStreak = 0,
  DateTime? createdAt,
}) {
  return Habit(
    id: id,
    title: title,
    description: description,
    createdAt: createdAt ?? DateTime(2026),
    completedDates: completedDates,
    currentStreak: currentStreak,
  );
}

Quote sampleQuote({String text = 'Keep going.', String? author = 'Ada'}) {
  return Quote(text: text, author: author);
}

/// Registers fallback values so mocktail can match custom types with `any()`.
void registerTestFallbackValues() {
  registerFallbackValue(sampleHabit());
  registerFallbackValue(sampleUser());
}

/// Wraps a widget in the app theme and optional providers for widget tests.
Widget buildTestApp({
  required Widget home,
  AuthService? authService,
  ThemeController? themeController,
  ThemeMode themeMode = ThemeMode.light,
}) {
  Widget app = MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: themeMode,
    home: home,
  );
  if (themeController != null) {
    app = ChangeNotifierProvider<ThemeController>.value(
      value: themeController,
      child: app,
    );
  }
  if (authService != null) {
    app = ChangeNotifierProvider<AuthService>.value(
      value: authService,
      child: app,
    );
  }
  return app;
}

/// Pushes [screen] from a launcher route and captures the value it pops with.
class ScreenLauncher extends StatefulWidget {
  final Widget Function() screenBuilder;
  final void Function(bool? result) onResult;

  const ScreenLauncher({
    super.key,
    required this.screenBuilder,
    required this.onResult,
  });

  @override
  State<ScreenLauncher> createState() => _ScreenLauncherState();
}

class _ScreenLauncherState extends State<ScreenLauncher> {
  Future<void> _open() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => widget.screenBuilder()),
    );
    widget.onResult(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: _open,
          child: const Text('Open screen'),
        ),
      ),
    );
  }
}

/// Accepts an async callback while keeping `unawaited` intent explicit.
void ignoreFuture(Future<void> future) {
  unawaited(future);
}
