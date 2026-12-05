import '../entities/habit.dart';
import '../entities/daily_track.dart';
import 'calculate_daily_metrics.dart';

class MonthlySummary {
  const MonthlySummary({
    required this.validDays,
    required this.habitPercentages,
    required this.completedDays,
    required this.bestHabit,
    required this.worstHabit,
  });

  final int validDays;
  final Map<int, double> habitPercentages;
  final int completedDays;
  final Habit? bestHabit;
  final Habit? worstHabit;
}

class CalculateMonthlySummary {
  int daysInMonth(int year, int month) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Month must be from 1 to 12');
    }
    if (year < 1) {
      throw ArgumentError.value(year, 'year', 'Year must be positive');
    }
    if (month == 2) {
      return _isLeapYear(year) ? 29 : 28;
    }
    const lengths = <int>[31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return lengths[month - 1];
  }

  MonthlySummary calculate({
    required int year,
    required int month,
    required List<Habit> habits,
    required List<DailyTrack> tracks,
  }) {
    final validDays = daysInMonth(year, month);
    final monthPrefix =
        '$year-${month.toString().padLeft(2, '0')}-';
    final monthTracks = tracks
        .where((track) => track.date.startsWith(monthPrefix))
        .toList();

    final activeHabits = habits.where((habit) {
      final monthEnd =
          '$year-${month.toString().padLeft(2, '0')}-${validDays.toString().padLeft(2, '0')}';
      return habit.createdDate.isNotEmpty &&
          habit.createdDate.compareTo(monthEnd) <= 0 &&
          habit.archivedDate == null &&
          habit.isActive;
    }).toList();

    final percentages = <int, double>{};
    for (final habit in activeHabits) {
      var markedDays = 0;
      for (var day = 1; day <= validDays; day++) {
        final date =
            '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        if (!habit.isActiveOn(date)) continue;

        final track = monthTracks.where((item) => item.date == date).firstOrNull;
        final isMarked = track?.habitLogs.any(
              (log) => log.habitId == habit.id && log.isCompleted,
            ) ??
            false;
        if (isMarked) markedDays++;
      }
      percentages[habit.id] = markedDays / validDays;
    }

    var completedDays = 0;
    for (var day = 1; day <= validDays; day++) {
      final date =
          '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      final activeForDay =
          habits.where((habit) => habit.isActiveOn(date)).toList();
      if (activeForDay.isEmpty) continue;

      final track = monthTracks.where((item) => item.date == date).firstOrNull;
      final result = CalculateDailyMetrics().calculate(
        habits: activeForDay,
        habitLogs: track?.habitLogs ?? const [],
        objectives: const [],
      );
      if (result.habitsCompletionRate == 1.0) completedDays++;
    }

    if (activeHabits.isEmpty) {
      return MonthlySummary(
        validDays: validDays,
        habitPercentages: percentages,
        completedDays: completedDays,
        bestHabit: null,
        worstHabit: null,
      );
    }

    activeHabits.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    var best = activeHabits.first;
    var worst = activeHabits.first;
    for (final habit in activeHabits) {
      final percentage = percentages[habit.id]!;
      final bestPercentage = percentages[best.id]!;
      final worstPercentage = percentages[worst.id]!;
      if (percentage > bestPercentage ||
          (percentage == bestPercentage &&
              habit.orderIndex < best.orderIndex)) {
        best = habit;
      }
      if (percentage < worstPercentage ||
          (percentage == worstPercentage &&
              habit.orderIndex < worst.orderIndex)) {
        worst = habit;
      }
    }

    return MonthlySummary(
      validDays: validDays,
      habitPercentages: percentages,
      completedDays: completedDays,
      bestHabit: best,
      worstHabit: worst,
    );
  }

  bool _isLeapYear(int year) =>
      year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
}
