import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/entities/habit.dart';
import 'package:habit_tracker/domain/entities/daily_track.dart';
import 'package:habit_tracker/domain/entities/habit_log.dart';
import 'package:habit_tracker/domain/usecases/calculate_monthly_summary.dart';

void main() {
  group('CalculateMonthlySummary', () {
    final january = Habit(id: 1, name: 'Read', orderIndex: 2, createdDate: '2025-01-01');
    final walking = Habit(id: 2, name: 'Walk', orderIndex: 1, createdDate: '2025-01-01');

    test('uses 31, 30, 28 and 29 valid month days', () {
      final useCase = CalculateMonthlySummary();

      expect(useCase.daysInMonth(2025, 1), 31);
      expect(useCase.daysInMonth(2025, 4), 30);
      expect(useCase.daysInMonth(2025, 2), 28);
      expect(useCase.daysInMonth(2024, 2), 29);
    });

    test('calculates habit percentages and completed days', () {
      final tracks = [
        DailyTrack(
          id: 1,
          date: '2025-01-01',
          habitLogs: const [HabitLog(habitId: 1, isCompleted: true)],
        ),
        DailyTrack(
          id: 2,
          date: '2025-01-02',
          habitLogs: const [HabitLog(habitId: 1, isCompleted: true)],
        ),
      ];

      final summary = CalculateMonthlySummary().calculate(
        year: 2025,
        month: 1,
        habits: [january],
        tracks: tracks,
      );

      expect(summary.validDays, 31);
      expect(summary.habitPercentages[january.id], closeTo(2 / 31, 0.0001));
      expect(summary.completedDays, 2);
    });

    test('counts completed days and resolves best/worst stable tie', () {
      final tracks = List.generate(31, (index) {
        final day = (index + 1).toString().padLeft(2, '0');
        return DailyTrack(
          date: '2025-01-$day',
          habitLogs: const [
            HabitLog(habitId: 1, isCompleted: true),
            HabitLog(habitId: 2, isCompleted: true),
          ],
        );
      });

      final summary = CalculateMonthlySummary().calculate(
        year: 2025,
        month: 1,
        habits: [january, walking],
        tracks: tracks,
      );

      expect(summary.completedDays, 31);
      expect(summary.bestHabit?.id, walking.id);
      expect(summary.worstHabit?.id, walking.id);
    });

    test('has no best or worst when no active habits', () {
      final archived = Habit(
        id: 3,
        name: 'Archived',
        createdDate: '2025-01-01',
        archivedDate: '2025-01-10',
      );
      final summary = CalculateMonthlySummary().calculate(
        year: 2025,
        month: 1,
        habits: [archived],
        tracks: const [],
      );

      expect(summary.bestHabit, isNull);
      expect(summary.worstHabit, isNull);
    });

    test('uses 28 and 29 days for February', () {
      final useCase = CalculateMonthlySummary();
      expect(
        useCase.calculate(year: 2025, month: 2, habits: [january], tracks: const []).validDays,
        28,
      );
      expect(
        useCase.calculate(year: 2024, month: 2, habits: [january], tracks: const []).validDays,
        29,
      );
    });
  });
}
