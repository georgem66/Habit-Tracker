import 'package:cloud_firestore/cloud_firestore.dart';

class Habit {
  final String id;
  final String title;
  final String description;
  final List<DateTime> completedDates;
  final DateTime createdAt;
  int currentStreak;

  Habit({
    required this.id,
    required this.title,
    required this.description,
    required this.createdAt,
    this.completedDates = const [],
    this.currentStreak = 0,
  });

  factory Habit.fromMap(Map<String, dynamic> data) {
    final rawDates = data['completedDates'];
    final completed = <DateTime>[];
    if (rawDates is Iterable) {
      for (final rawDate in rawDates) {
        final parsed = _parseDate(rawDate);
        if (parsed != null) {
          completed.add(parsed);
        }
      }
    }

    final habit = Habit(
      id: (data['id'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      createdAt: _parseDate(data['createdAt']) ?? DateTime.now(),
      completedDates: completed,
    );
    habit.calculateStreak();
    return habit;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
      'completedDates': completedDates
          .map(Timestamp.fromDate)
          .toList(growable: false),
      'currentStreak': currentStreak,
    };
  }

  Habit copyWith({
    String? id,
    String? title,
    String? description,
    List<DateTime>? completedDates,
    DateTime? createdAt,
    int? currentStreak,
  }) {
    return Habit(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      completedDates: completedDates ?? this.completedDates,
      createdAt: createdAt ?? this.createdAt,
      currentStreak: currentStreak ?? this.currentStreak,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  bool isCompletedToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return completedDates.any((date) {
      final normalized = DateTime(date.year, date.month, date.day);
      return normalized == today;
    });
  }

  /// Calculates the current streak of consecutive days ending today or
  /// yesterday. A streak completed yesterday but not yet today stays alive.
  void calculateStreak() {
    if (completedDates.isEmpty) {
      currentStreak = 0;
      return;
    }

    final completedDays = completedDates
        .map((date) => DateTime(date.year, date.month, date.day))
        .toSet();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    DateTime cursor;
    if (completedDays.contains(today)) {
      cursor = today;
    } else if (completedDays.contains(yesterday)) {
      cursor = yesterday;
    } else {
      currentStreak = 0;
      return;
    }

    var streak = 0;
    while (completedDays.contains(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    currentStreak = streak;
  }
}
