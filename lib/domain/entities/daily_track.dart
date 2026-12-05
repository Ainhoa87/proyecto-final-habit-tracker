import '../date_validator.dart';
import 'habit_log.dart';
import 'daily_objective.dart';

class DailyTrack {
  const DailyTrack({
    this.id = 0,
    required this.date,
    this.habitLogs = const [],
    this.objectives = const [],
  });

  final int id;
  final String date;
  final List<HabitLog> habitLogs;
  List<HabitLog> get logs => habitLogs;
  final List<DailyObjective> objectives;

  bool get isValid => DateValidator.isValid(date);
}
