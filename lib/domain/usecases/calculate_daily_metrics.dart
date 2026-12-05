import '../entities/habit.dart';
import '../entities/habit_log.dart';
import '../entities/daily_objective.dart';

class DailyMetrics {
  const DailyMetrics({
    required this.habitsCompletionRate,
    required this.objectivesCompletionRate,
    required this.dailyScore,
  });

  final double habitsCompletionRate;
  final double? objectivesCompletionRate;
  final double dailyScore;
}

class CalculateDailyMetrics {
  DailyMetrics calculate({
    required List<Habit> habits,
    required List<HabitLog> habitLogs,
    required List<DailyObjective> objectives,
  }) {
    final habitsCompletionRate =
        habits.isEmpty ? 0.0 : _completedHabitCount(habits, habitLogs) / habits.length;

    final validObjectives =
        objectives.where((objective) => objective.isValid).toList();
    final objectivesCompletionRate = validObjectives.isEmpty
        ? null
        : validObjectives.where((objective) => objective.isCompleted).length /
            validObjectives.length;

    final dailyScore = objectivesCompletionRate == null
        ? habitsCompletionRate
        : (habitsCompletionRate + objectivesCompletionRate) / 2;

    return DailyMetrics(
      habitsCompletionRate: habitsCompletionRate,
      objectivesCompletionRate: objectivesCompletionRate?.toDouble(),
      dailyScore: dailyScore,
    );
  }

  int _completedHabitCount(
    List<Habit> habits,
    List<HabitLog> habitLogs,
  ) {
    final activeIds = habits.map((habit) => habit.id).toSet();
    return habitLogs
        .where(
          (log) =>
              log.isCompleted &&
              activeIds.contains(log.habitId),
        )
        .map((log) => log.habitId)
        .toSet()
        .length;
  }
}
