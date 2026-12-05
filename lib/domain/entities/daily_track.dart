import '../date_validator.dart';
import 'habit_log.dart';
import 'daily_objective.dart';

class DailyTrack {
  DailyTrack({
    this.id = 0,
    required String date,
    List<HabitLog> habitLogs = const [],
    List<DailyObjective> objectives = const [],
  }) : date = DateValidator.normalizeOrThrow(date),
       habitLogs = List.unmodifiable(habitLogs),
       objectives = List.unmodifiable(objectives);

  final int id;
  final String date;
  final List<HabitLog> habitLogs;
  List<HabitLog> get logs => habitLogs;
  final List<DailyObjective> objectives;

  bool get isValid => DateValidator.isValid(date);
}
