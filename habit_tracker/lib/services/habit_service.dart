import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:habit_tracker/exceptions/habit_limit_exception.dart';
import 'package:habit_tracker/models/habit.dart';

class HabitService {
  HabitService({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  static const int _freeHabitLimit = 3;
  static const int _premiumHabitLimit = 10;
  static const int _pointsPerCompletion = 10;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>>? _habitsCollection() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return null;
    }
    return _db.collection('users').doc(userId).collection('habits');
  }

  // Get all habits for the current user
  Stream<List<Habit>> getHabits() {
    final collection = _habitsCollection();
    if (collection == null) {
      return Stream<List<Habit>>.value(const <Habit>[]);
    }

    return collection.orderBy('createdAt', descending: true).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs.map((doc) {
        final data = Map<String, dynamic>.from(doc.data());
        data['id'] = doc.id;
        return Habit.fromMap(data);
      }).toList();
    });
  }

  // Create a new habit
  Future<Habit> createHabit(String title, String description) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw const HabitLimitException('You need to be signed in first.');
    }

    try {
      final collection = _db
          .collection('users')
          .doc(userId)
          .collection('habits');
      final existingHabits = await collection.get();
      final userDoc = await _db.collection('users').doc(userId).get();
      final userData = userDoc.data() ?? const <String, dynamic>{};
      final isPremium = userData['isPremium'] == true;
      final maxHabits =
          (userData['maxHabits'] as num?)?.toInt() ??
          (isPremium ? _premiumHabitLimit : _freeHabitLimit);

      if (existingHabits.docs.length >= maxHabits) {
        throw HabitLimitException(
          isPremium
              ? 'You have reached your habit limit. Delete a habit to add another.'
              : 'Free accounts can track up to $_freeHabitLimit habits. '
                    'Upgrade to Premium for up to $_premiumHabitLimit.',
        );
      }

      final docRef = collection.doc();
      final newHabit = Habit(
        id: docRef.id,
        title: title,
        description: description,
        createdAt: DateTime.now(),
      );
      await docRef.set(newHabit.toMap());
      return newHabit;
    } on HabitLimitException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error creating habit: $e');
      }
      throw Exception('Could not create the habit. Please try again.');
    }
  }

  // Update a habit
  Future<void> updateHabit(Habit habit) async {
    final collection = _habitsCollection();
    if (collection == null) {
      return;
    }
    try {
      await collection.doc(habit.id).update(habit.toMap());
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating habit: $e');
      }
      rethrow;
    }
  }

  // Delete a habit
  Future<void> deleteHabit(String habitId) async {
    final collection = _habitsCollection();
    if (collection == null) {
      return;
    }
    try {
      await collection.doc(habitId).delete();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error deleting habit: $e');
      }
      rethrow;
    }
  }

  // Mark a habit as completed for today (once per day, +10 points).
  // The completion and points update run in one Firestore transaction so
  // concurrent taps or devices cannot award points twice for the same day.
  // Returns true only when this call recorded a new completion.
  Future<bool> completeHabit(Habit habit) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return false;
    }

    try {
      final userRef = _db.collection('users').doc(userId);
      final docRef = userRef.collection('habits').doc(habit.id);
      return await _db.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(docRef);
        final data = snapshot.data();
        if (data == null) {
          return false;
        }

        final storedData = Map<String, dynamic>.from(data)
          ..['id'] = snapshot.id;
        final storedHabit = Habit.fromMap(storedData);
        if (storedHabit.isCompletedToday()) {
          return false;
        }

        final now = DateTime.now();
        storedHabit.completedDates.add(now);
        storedHabit.calculateStreak();

        transaction.update(docRef, {
          'completedDates': FieldValue.arrayUnion([Timestamp.fromDate(now)]),
          'currentStreak': storedHabit.currentStreak,
        });
        transaction.update(userRef, {
          'points': FieldValue.increment(_pointsPerCompletion),
        });
        return true;
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error completing habit: $e');
      }
      rethrow;
    }
  }
}
