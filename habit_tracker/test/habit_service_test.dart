import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/exceptions/habit_limit_exception.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/services/habit_service.dart';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  late HabitService service;

  DateTime dayOffset(int offset) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + offset, 12);
  }

  Future<void> seedUser({
    int points = 0,
    bool isPremium = false,
    int? maxHabits,
  }) async {
    await db.collection('users').doc('user-1').set({
      'id': 'user-1',
      'email': 'ada@example.com',
      'displayName': 'Ada',
      'points': points,
      'isPremium': isPremium,
      if (maxHabits != null) 'maxHabits': maxHabits,
    });
  }

  Future<Habit> seedHabit({
    String id = 'habit-1',
    String title = 'Read',
    List<DateTime> completedDates = const [],
    DateTime? createdAt,
  }) async {
    final habit = Habit(
      id: id,
      title: title,
      description: 'Seeded habit',
      createdAt: createdAt ?? DateTime(2026),
      completedDates: completedDates,
    );
    await db
        .collection('users')
        .doc('user-1')
        .collection('habits')
        .doc(id)
        .set(habit.toMap());
    return habit;
  }

  CollectionReference<Map<String, dynamic>> habitsCollection() =>
      db.collection('users').doc('user-1').collection('habits');

  setUp(() {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'user-1', email: 'ada@example.com'),
    );
    service = HabitService(db: db, auth: auth);
  });

  group('without a signed-in user', () {
    test('reads return empty and mutations are no-ops', () async {
      final signedOut = HabitService(db: db, auth: MockFirebaseAuth());
      final habit = Habit(
        id: 'habit-1',
        title: 'Read',
        description: '',
        createdAt: dayOffset(-1),
      );

      expect(await signedOut.getHabits().first, isEmpty);
      await expectLater(
        signedOut.createHabit('Read', ''),
        throwsA(
          isA<HabitLimitException>().having(
            (error) => error.message,
            'message',
            contains('signed in'),
          ),
        ),
      );
      await signedOut.updateHabit(habit);
      await signedOut.deleteHabit(habit.id);
      expect(await signedOut.completeHabit(habit), isFalse);

      final docs = await db.collection('users').get();
      expect(docs.docs, isEmpty);
    });
  });

  group('createHabit', () {
    test('persists Timestamp fields and returns the created habit', () async {
      await seedUser();

      final habit = await service.createHabit('Read', '10 pages a day');

      expect(habit.id, isNotEmpty);
      expect(habit.title, 'Read');
      expect(habit.description, '10 pages a day');
      expect(habit.completedDates, isEmpty);
      expect(habit.currentStreak, 0);

      final doc = await habitsCollection().doc(habit.id).get();
      final data = doc.data()!;
      expect(data['id'], habit.id);
      expect(data['title'], 'Read');
      expect(data['description'], '10 pages a day');
      expect(data['createdAt'], isA<Timestamp>());
      expect(data['completedDates'], isEmpty);
      expect(data['currentStreak'], 0);
    });

    test(
      'enforces the 3-habit free limit and the 10-habit premium limit',
      () async {
        await seedUser();

        for (var i = 0; i < 3; i++) {
          await service.createHabit('Habit $i', '');
        }
        expect((await habitsCollection().get()).docs, hasLength(3));

        await expectLater(
          service.createHabit('Habit 3', ''),
          throwsA(
            isA<HabitLimitException>().having(
              (error) => error.message,
              'message',
              allOf(contains('up to 3'), contains('Premium')),
            ),
          ),
        );
        expect((await habitsCollection().get()).docs, hasLength(3));

        await db.collection('users').doc('user-1').update({
          'isPremium': true,
          'maxHabits': 10,
        });
        for (var i = 3; i < 10; i++) {
          await service.createHabit('Habit $i', '');
        }
        expect((await habitsCollection().get()).docs, hasLength(10));

        await expectLater(
          service.createHabit('Habit 10', ''),
          throwsA(
            isA<HabitLimitException>().having(
              (error) => error.message,
              'message',
              contains('reached your habit limit'),
            ),
          ),
        );
        expect((await habitsCollection().get()).docs, hasLength(10));
      },
    );

    test(
      'premium profiles without maxHabits fall back to the premium limit',
      () async {
        await seedUser(isPremium: true);

        for (var i = 0; i < 4; i++) {
          await service.createHabit('Habit $i', '');
        }

        expect((await habitsCollection().get()).docs, hasLength(4));
      },
    );
  });

  group('reading, updating, and deleting habits', () {
    test('getHabits maps document ids and orders newest first', () async {
      await seedUser();
      await seedHabit(id: 'older', title: 'Older', createdAt: DateTime(2026));
      await seedHabit(
        id: 'newer',
        title: 'Newer',
        createdAt: DateTime(2026, 1, 3),
      );
      await seedHabit(
        id: 'middle',
        title: 'Middle',
        createdAt: DateTime(2026, 1, 2),
      );

      final habits = await service.getHabits().first;

      expect(habits.map((habit) => habit.id), ['newer', 'middle', 'older']);
      expect(habits.map((habit) => habit.title), ['Newer', 'Middle', 'Older']);
    });

    test(
      'getHabits falls back to the document id when a doc omits it',
      () async {
        await seedUser();
        await habitsCollection().doc('doc-id-only').set({
          'title': 'No stored id',
          'description': '',
          'createdAt': Timestamp.fromDate(DateTime(2026)),
          'completedDates': <Timestamp>[],
          'currentStreak': 0,
        });

        final habits = await service.getHabits().first;

        expect(habits, hasLength(1));
        expect(habits.single.id, 'doc-id-only');
        expect(habits.single.title, 'No stored id');
      },
    );

    test('updateHabit persists changed fields', () async {
      await seedUser();
      final created = await service.createHabit('Read', '10 pages');
      final updated = Habit(
        id: created.id,
        title: 'Read more',
        description: '20 pages',
        createdAt: created.createdAt,
        completedDates: [dayOffset(0)],
        currentStreak: 1,
      );

      await service.updateHabit(updated);

      final data = (await habitsCollection().doc(created.id).get()).data()!;
      expect(data['title'], 'Read more');
      expect(data['description'], '20 pages');
      expect(data['completedDates'], hasLength(1));
      expect((data['completedDates'] as List).single, isA<Timestamp>());
      expect(data['currentStreak'], 1);
    });

    test('deleteHabit removes the document', () async {
      await seedUser();
      final created = await service.createHabit('Delete me', '');

      await service.deleteHabit(created.id);

      expect((await habitsCollection().doc(created.id).get()).exists, isFalse);
      expect((await habitsCollection().get()).docs, isEmpty);
    });
  });

  group('completeHabit', () {
    test('adds today once, increments streak, and awards 10 points', () async {
      await seedUser(points: 30);
      await seedHabit(completedDates: [dayOffset(-1)]);
      final habit = Habit(
        id: 'habit-1',
        title: 'Read',
        description: 'Seeded habit',
        createdAt: DateTime(2026),
        completedDates: [dayOffset(-1)],
      );

      expect(await service.completeHabit(habit), isTrue);
      await pumpEventQueue();

      var habitData = (await habitsCollection().doc('habit-1').get()).data()!;
      var dates = habitData['completedDates'] as List;
      expect(dates, hasLength(2));
      expect(dates.every((date) => date is Timestamp), isTrue);
      expect(
        dates.any(
          (date) => _sameDay((date as Timestamp).toDate(), dayOffset(0)),
        ),
        isTrue,
      );
      expect(habitData['currentStreak'], 2);
      var userData = (await db.collection('users').doc('user-1').get()).data()!;
      expect(userData['points'], 40);

      // A second completion on the same day must not duplicate or re-award.
      expect(await service.completeHabit(habit), isFalse);
      await pumpEventQueue();

      habitData = (await habitsCollection().doc('habit-1').get()).data()!;
      dates = habitData['completedDates'] as List;
      expect(dates, hasLength(2));
      expect(habitData['currentStreak'], 2);
      userData = (await db.collection('users').doc('user-1').get()).data()!;
      expect(userData['points'], 40);
    });

    test('starts a streak at 1 for a habit with no completions', () async {
      await seedUser(points: 5);
      await seedHabit(id: 'fresh');
      final habit = Habit(
        id: 'fresh',
        title: 'Read',
        description: 'Seeded habit',
        createdAt: DateTime(2026),
      );

      expect(await service.completeHabit(habit), isTrue);
      await pumpEventQueue();

      final data = (await habitsCollection().doc('fresh').get()).data()!;
      final dates = data['completedDates'] as List;
      expect(dates, hasLength(1));
      expect(
        _sameDay((dates.single as Timestamp).toDate(), dayOffset(0)),
        isTrue,
      );
      expect(data['currentStreak'], 1);
      final userData = (await db.collection('users').doc('user-1').get())
          .data()!;
      expect(userData['points'], 15);
    });

    test('does nothing when the habit document is missing', () async {
      await seedUser(points: 15);
      final missing = Habit(
        id: 'missing',
        title: 'Missing',
        description: '',
        createdAt: dayOffset(-1),
      );

      expect(await service.completeHabit(missing), isFalse);
      await pumpEventQueue();

      expect((await habitsCollection().doc('missing').get()).exists, isFalse);
      final userData = (await db.collection('users').doc('user-1').get())
          .data()!;
      expect(userData['points'], 15);
    });
  });
}
