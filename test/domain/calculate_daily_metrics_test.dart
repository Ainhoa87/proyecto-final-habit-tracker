import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/entities/habit.dart';
import 'package:habit_tracker/domain/entities/habit_log.dart';
import 'package:habit_tracker/domain/entities/daily_objective.dart';
import 'package:habit_tracker/domain/usecases/calculate_daily_metrics.dart';

void main() {
  group('CalculateDailyMetrics', () {
    test('calculates habit and objective rates and daily score', () {
      final result = CalculateDailyMetrics().calculate(
        habits: [
          Habit(id: 1, name: 'A', orderIndex: 1, createdDate: '2025-01-01'),
          Habit(id: 2, name: 'B', orderIndex: 2, createdDate: '2025-01-01'),
          Habit(id: 3, name: 'C', orderIndex: 3, createdDate: '2025-01-01'),
        ],
        habitLogs: const [
          HabitLog(habitId: 1, isCompleted: true),
          HabitLog(habitId: 2, isCompleted: true),
          HabitLog(habitId: 3, isCompleted: false),
        ],
        objectives: [
          DailyObjective(id: 1, text: 'Uno', isCompleted: true),
          DailyObjective(id: 2, text: 'Dos', isCompleted: false),
        ],
      );

      expect(result.habitsCompletionRate, closeTo(2 / 3, 0.0001));
      expect(result.objectivesCompletionRate, 0.5);
      expect(result.dailyScore, closeTo((2 / 3 + 0.5) / 2, 0.0001));
    });

    test('returns zero habits rate with no active habits', () {
      const result = <double?>[];
      expect(result, isEmpty);

      final metrics = CalculateDailyMetrics().calculate(
        habits: const [],
        habitLogs: const [],
        objectives: const [],
      );
      expect(metrics.habitsCompletionRate, 0.0);
      expect(metrics.objectivesCompletionRate, isNull);
      expect(metrics.dailyScore, 0.0);
    });

    test('ignores empty objective text and null when no written objectives', () {
      final withEmpty = CalculateDailyMetrics().calculate(
        habits: const [],
        habitLogs: const [],
        objectives: [
          DailyObjective(id: 1, text: ' ', isCompleted: true),
        ],
      );
      expect(withEmpty.objectivesCompletionRate, isNull);

      final valid = CalculateDailyMetrics().calculate(
        habits: const [],
        habitLogs: const [],
        objectives: [
          DailyObjective(id: 1, text: 'Uno', isCompleted: true),
          DailyObjective(id: 2, text: 'Dos', isCompleted: false),
        ],
      );
      expect(valid.objectivesCompletionRate, 0.5);
    });

    test('daily score equals habits rate when objectives are absent', () {
      final result = CalculateDailyMetrics().calculate(
        habits: [
          Habit(id: 1, name: 'A', createdDate: '2025-01-01'),
        ],
        habitLogs: const [HabitLog(habitId: 1, isCompleted: true)],
        objectives: const [],
      );
      expect(result.objectivesCompletionRate, isNull);
      expect(result.dailyScore, 1.0);
    });
  });
}
