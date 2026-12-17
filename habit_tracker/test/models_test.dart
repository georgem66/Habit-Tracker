import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/quote.dart';
import 'package:habit_tracker/models/user.dart';

void main() {
  group('UserModel', () {
    test('stores and restores fields', () {
      const user = UserModel(
        id: 'test123',
        email: 'test@example.com',
        displayName: 'Test User',
        points: 100,
        isPremium: true,
        maxHabits: 10,
      );

      expect(user.id, 'test123');
      expect(user.email, 'test@example.com');
      expect(user.displayName, 'Test User');
      expect(user.points, 100);
      expect(user.isPremium, isTrue);
      expect(user.maxHabits, 10);

      final restored = UserModel.fromMap(user.toMap());
      expect(restored.id, user.id);
      expect(restored.email, user.email);
      expect(restored.displayName, user.displayName);
      expect(restored.points, user.points);
      expect(restored.isPremium, user.isPremium);
      expect(restored.maxHabits, user.maxHabits);
    });

    test('fromMap applies defaults for optional fields', () {
      final user = UserModel.fromMap({'id': 'u1', 'email': 'a@b.com'});
      expect(user.displayName, 'User');
      expect(user.points, 0);
      expect(user.isPremium, isFalse);
      expect(user.maxHabits, 3);
    });

    test('copyWith updates only specified fields', () {
      const user = UserModel(
        id: 'test123',
        email: 'test@example.com',
        displayName: 'Test User',
        points: 100,
      );
      final updated = user.copyWith(
        points: 200,
        isPremium: true,
        maxHabits: 10,
      );
      expect(updated.id, user.id);
      expect(updated.email, user.email);
      expect(updated.displayName, user.displayName);
      expect(updated.points, 200);
      expect(updated.isPremium, isTrue);
      expect(updated.maxHabits, 10);
    });
  });

  group('Habit', () {
    DateTime day(DateTime now, int offset) =>
        DateTime(now.year, now.month, now.day + offset, 12);

    Habit habitWith(DateTime now, List<int> dayOffsets) {
      return Habit(
        id: 'habit123',
        title: 'Morning Exercise',
        description: 'Exercise for 30 minutes',
        createdAt: day(now, -30),
        completedDates: dayOffsets.map((offset) => day(now, offset)).toList(),
      );
    }

    test('creates with defaults and detects today completion', () {
      final now = DateTime.now();
      final empty = habitWith(now, const []);
      expect(empty.id, 'habit123');
      expect(empty.currentStreak, 0);
      expect(empty.isCompletedToday(), isFalse);

      empty.calculateStreak();
      expect(empty.currentStreak, 0);

      final completed = habitWith(now, const [0]);
      expect(completed.isCompletedToday(), isTrue);
    });

    test('counts consecutive days ending today', () {
      final now = DateTime.now();
      final habit = habitWith(now, const [0, -1, -2]);
      habit.calculateStreak();
      expect(habit.currentStreak, 3);
    });

    test('keeps streak alive when last completion was yesterday', () {
      final now = DateTime.now();
      final habit = habitWith(now, const [-1]);
      habit.calculateStreak();
      expect(habit.currentStreak, 1);

      final twoDays = habitWith(now, const [-1, -2]);
      twoDays.calculateStreak();
      expect(twoDays.currentStreak, 2);
    });

    test('stops at gaps and ignores duplicates or future dates', () {
      final now = DateTime.now();
      final gap = habitWith(now, const [0, -2]);
      gap.calculateStreak();
      expect(gap.currentStreak, 1);

      final duplicate = habitWith(now, const [0, 0, -1]);
      duplicate.calculateStreak();
      expect(duplicate.currentStreak, 2);

      final future = habitWith(now, const [1]);
      future.calculateStreak();
      expect(future.currentStreak, 0);

      final stale = habitWith(now, const [-3, -4]);
      stale.calculateStreak();
      expect(stale.currentStreak, 0);
    });

    test('serializes to Timestamp values and restores from map', () {
      final now = DateTime.now();
      final habit = habitWith(now, const [0, -1]);
      habit.calculateStreak();

      final map = habit.toMap();
      expect(map['createdAt'], isA<Timestamp>());
      final dates = map['completedDates'] as List<dynamic>;
      expect(dates, hasLength(2));
      expect(dates.every((date) => date is Timestamp), isTrue);

      final restored = Habit.fromMap({...map, 'id': 'habit123'});
      expect(restored.id, 'habit123');
      expect(restored.title, habit.title);
      expect(restored.description, habit.description);
      expect(restored.completedDates, hasLength(2));
      expect(restored.currentStreak, 2);
      expect(restored.isCompletedToday(), isTrue);
    });

    test('fromMap recalculates stale stored streaks and accepts DateTime', () {
      final now = DateTime.now();
      final restored = Habit.fromMap({
        'id': 'h1',
        'title': 'Read',
        'description': '',
        'createdAt': day(now, -10),
        'completedDates': [day(now, 0), day(now, -1)],
        'currentStreak': 99,
      });
      expect(restored.currentStreak, 2);

      final fromTimestamps = Habit.fromMap({
        'id': 'h2',
        'title': 'Read',
        'description': '',
        'createdAt': Timestamp.fromDate(day(now, -10)),
        'completedDates': [Timestamp.fromDate(day(now, 0))],
        'currentStreak': 0,
      });
      expect(fromTimestamps.currentStreak, 1);
    });

    test('copyWith changes editable fields and preserves history', () {
      final now = DateTime.now();
      final original = habitWith(now, const [0, -1, -2])..calculateStreak();

      final edited = original.copyWith(
        title: 'Evening Exercise',
        description: '',
      );

      expect(edited.id, original.id);
      expect(edited.title, 'Evening Exercise');
      expect(edited.description, isEmpty);
      expect(edited.createdAt, original.createdAt);
      expect(edited.completedDates, original.completedDates);
      expect(edited.currentStreak, 3);
      expect(edited.isCompletedToday(), isTrue);
    });

    test('copyWith without arguments keeps every field', () {
      final now = DateTime.now();
      final original = habitWith(now, const [0, -1])..calculateStreak();

      final copy = original.copyWith();

      expect(copy.id, original.id);
      expect(copy.title, original.title);
      expect(copy.description, original.description);
      expect(copy.createdAt, original.createdAt);
      expect(copy.completedDates, original.completedDates);
      expect(copy.currentStreak, original.currentStreak);
    });
  });

  group('Quote', () {
    test('fromMap and toString', () {
      const quote = Quote(
        text: 'The secret of getting ahead is getting started.',
        author: 'Mark Twain',
      );
      expect(quote.text, 'The secret of getting ahead is getting started.');
      expect(quote.author, 'Mark Twain');
      expect(quote.toString(), contains('Mark Twain'));

      final parsed = Quote.fromMap({
        'text': 'Success is not final, failure is not fatal.',
        'author': 'Winston Churchill',
      });
      expect(parsed.text, 'Success is not final, failure is not fatal.');
      expect(parsed.author, 'Winston Churchill');
    });
  });
}
