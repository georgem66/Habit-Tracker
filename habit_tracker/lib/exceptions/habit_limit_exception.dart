class HabitLimitException implements Exception {
  final String message;

  const HabitLimitException(this.message);

  @override
  String toString() => message;
}
