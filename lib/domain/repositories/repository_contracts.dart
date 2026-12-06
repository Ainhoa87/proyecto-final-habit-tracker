import '../entities/daily_objective.dart';
import '../entities/daily_track.dart';
import '../entities/habit.dart';
import '../entities/habit_log.dart';
import '../services/action_guard_service.dart';
import '../value_objects/date_only.dart';

class HabitDraft {
  HabitDraft({
    required String name,
    required this.createdDate,
    this.orderIndex = 0,
  }) : name = name.trim() {
    if (this.name.isEmpty || this.name.length > 100) {
      throw ArgumentError.value(
        name,
        'name',
        'Habit text must contain 1 to 100 characters',
      );
    }
  }

  final String name;
  final DateOnly createdDate;
  final int orderIndex;
}

class DailyTrackSnapshot {
  DailyTrackSnapshot({required DailyTrack track})
    : track = DailyTrack(
        id: track.id,
        date: DateOnly.parse(track.date).value,
        habitLogs: List.unmodifiable(track.habitLogs),
        objectives: List.unmodifiable(track.objectives),
      );

  final DailyTrack track;

  DateOnly get date => DateOnly.parse(track.date);
  List<HabitLog> get habitLogs => track.habitLogs;
  List<DailyObjective> get objectives => track.objectives;
}

class DailyTrackSummary {
  const DailyTrackSummary({
    required this.id,
    required this.date,
    required this.completedHabitCount,
    required this.objectiveCount,
  });

  final int id;
  final DateOnly date;
  final int completedHabitCount;
  final int objectiveCount;
}

enum ExistingDatePolicy { preserveExisting, replaceConfirmed }

enum UpsertStatus { inserted, unchanged, dateAlreadyExists, replaced }

class UpsertResult {
  const UpsertResult({required this.status, this.trackId});

  final UpsertStatus status;
  final int? trackId;

  bool get changed =>
      status == UpsertStatus.inserted || status == UpsertStatus.replaced;
}

abstract interface class HabitRepository {
  Future<List<Habit>> listOrdered();
  Future<List<Habit>> listActiveFor(DateOnly date);
  Future<Habit> create(HabitDraft draft);
  Future<void> update(Habit habit);
  Future<void> reorder(List<int> orderedHabitIds);
  Future<void> archive(
    int habitId,
    DateOnly archivedDate, {
    required ActionGuardResult authorization,
  });
}

abstract interface class DailyTrackRepository {
  Future<DailyTrackSnapshot?> getByDate(DateOnly date);
  Future<List<DailyTrackSummary>> getBetween(DateOnly start, DateOnly end);
  Future<UpsertResult> upsertByDate(
    DailyTrackSnapshot snapshot, {
    required ExistingDatePolicy existingDatePolicy,
    ActionGuardResult? authorization,
  });
  Future<void> deleteByDate(
    DateOnly date, {
    required ActionGuardResult authorization,
  });
}
