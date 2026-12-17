import 'package:flutter/material.dart';

class StreakCounter extends StatelessWidget {
  final int streak;

  const StreakCounter({super.key, required this.streak});

  @override
  Widget build(BuildContext context) {
    final color = _streakColor(Theme.of(context).brightness);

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

  Color _streakColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    if (streak >= 30) {
      return isDark ? Colors.purple.shade200 : Colors.purple.shade700;
    }
    if (streak >= 14) {
      return isDark ? Colors.orange.shade300 : const Color(0xFFB45309);
    }
    if (streak >= 7) {
      return isDark ? Colors.blue.shade200 : Colors.blue.shade700;
    }
    if (streak >= 3) {
      return isDark ? Colors.green.shade300 : Colors.green.shade800;
    }
    return isDark ? Colors.grey.shade400 : Colors.grey.shade700;
  }
}
