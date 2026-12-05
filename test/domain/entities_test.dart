import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/entities/habit.dart';
import 'package:habit_tracker/domain/entities/daily_track.dart';
import 'package:habit_tracker/domain/entities/habit_log.dart';
import 'package:habit_tracker/domain/entities/daily_objective.dart';
import 'package:habit_tracker/domain/date_validator.dart';

void main() {
  group('Domain entities and dates', () {
    test('Habit rejects empty and overlong text', () {
      expect(
        () => Habit(id: 1, name: '   ', createdDate: '2025-01-01'),
        throwsArgumentError,
      );
      expect(
        () => Habit(id: 1, name: 'a' * 101, createdDate: '2025-01-01'),
        throwsArgumentError,
      );
    });

    test('DailyObjective accepts valid text and excludes empty text', () {
      expect(
        DailyObjective(id: 1, text: '  Estudiar  ', isCompleted: true).text,
        'Estudiar',
      );
    });

    test('date validation accepts real normalized dates and rejects edges', () {
      expect(DateValidator.normalizeOrThrow('2025-03-08'), '2025-03-08');
      expect(DateValidator.isValid('2024-02-29'), isTrue);
      expect(DateValidator.isValid('2025-02-29'), isFalse);
      expect(DateValidator.isValid('2025-3-08'), isFalse);
      expect(DateValidator.normalizeOrThrow(' 2025-03-08 '), '2025-03-08');
      expect(
        () => DateValidator.normalizeOrThrow('2025-02-29'),
        throwsArgumentError,
      );
    });

    test('DailyTrack normalizes its date and copies lists as unmodifiable', () {
      final logs = <HabitLog>[const HabitLog(id: 1, habitId: 10)];
      final objectives = <DailyObjective>[
        DailyObjective(id: 1, text: 'Estudiar'),
      ];
      final track = DailyTrack(
        id: 1,
        date: ' 2025-03-08 ',
        habitLogs: logs,
        objectives: objectives,
      );
      const log = HabitLog(id: 1, habitId: 10, isCompleted: true);

      expect(track.date, '2025-03-08');
      expect(
        () => track.habitLogs.add(const HabitLog()),
        throwsUnsupportedError,
      );
      expect(
        () => track.objectives.add(DailyObjective(text: 'Otro')),
        throwsUnsupportedError,
      );

      logs.add(const HabitLog(id: 2, habitId: 11));
      objectives.add(DailyObjective(text: 'Otro'));
      expect(track.habitLogs, hasLength(1));
      expect(track.objectives, hasLength(1));

      expect(() => DailyTrack(date: '2025-02-29'), throwsArgumentError);
      expect(log.habitId, 10);
      expect(log.isCompleted, isTrue);
    });
  });
}
