import 'package:flutter/material.dart';

class StreakCounter extends StatelessWidget {
  final int streak;

  const StreakCounter({super.key, required this.streak});

  @override
  Widget build(BuildContext context) {
    final color = _streakColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, color: color, size: 18),
          const SizedBox(width: 4),
          Text(
            '$streak day${streak == 1 ? '' : 's'} streak',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Color get _streakColor {
    if (streak >= 30) {
      return Colors.purple;
    }
    if (streak >= 14) {
      return Colors.orange;
    }
    if (streak >= 7) {
      return Colors.blue;
    }
    if (streak >= 3) {
      return Colors.green;
    }
    return Colors.grey;
  }
}
