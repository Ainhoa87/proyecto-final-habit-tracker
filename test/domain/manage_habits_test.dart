import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/entities/habit.dart';
import 'package:habit_tracker/domain/repositories/repository_contracts.dart';
import 'package:habit_tracker/domain/services/action_guard_service.dart';
import 'package:habit_tracker/domain/usecases/manage_habits.dart';
import 'package:habit_tracker/domain/value_objects/date_only.dart';

void main() {
  late _RecordingHabitRepository repository;
  late ActionGuardService guard;
  late ManageHabits manageHabits;

  setUp(() {
    repository = _RecordingHabitRepository();
    guard = ActionGuardService();
    manageHabits = ManageHabits(repository: repository, actionGuard: guard);
  });

  test('normalizes a new habit name before persistence', () async {
    final habit = await manageHabits.create(
      name: '  Leer cada día  ',
      createdDate: DateOnly(2025, 1, 1),
      orderIndex: 3,
    );

    expect(habit.name, 'Leer cada día');
    expect(repository.createdHabit?.name, 'Leer cada día');
    expect(repository.createdHabit?.orderIndex, 3);
  });

  test('refuses blank names before persistence', () {
    expect(
      () => manageHabits.create(
        name: '   ',
        createdDate: DateOnly(2025, 1, 1),
        orderIndex: 0,
      ),
      throwsArgumentError,
    );
    expect(repository.createdHabit, isNull);
  });

  test(
    'archives only after explicit confirmation and records impact',
    () async {
      final denied = await manageHabits.archive(
        habitId: 4,
        archivedDate: DateOnly(2025, 1, 3),
        confirmed: false,
      );

      expect(denied, isFalse);
      expect(repository.archiveCalls, 0);
      expect(guard.auditLog.single.authorized, isFalse);

      final archived = await manageHabits.archive(
        habitId: 4,
        archivedDate: DateOnly(2025, 1, 3),
        confirmed: true,
      );

      expect(archived, isTrue);
      expect(repository.archiveCalls, 1);
      expect(repository.archivedHabitId, 4);
      expect(repository.archiveAuthorization?.authorized, isTrue);
      expect(
        guard.auditLog.last.toMap()['impact'],
        'habit_archived_history_retained',
      );
    },
  );
}

class _RecordingHabitRepository implements HabitRepository {
  Habit? createdHabit;
  int archiveCalls = 0;
  int? archivedHabitId;
  ActionGuardResult? archiveAuthorization;

  @override
  Future<Habit> create(HabitDraft draft) async {
    createdHabit = Habit(
      name: draft.name,
      createdDate: draft.createdDate.value,
      orderIndex: draft.orderIndex,
    );
    return createdHabit!;
  }

  @override
  Future<void> archive(
    int habitId,
    DateOnly archivedDate, {
    required ActionGuardResult authorization,
  }) async {
    archiveCalls++;
    archivedHabitId = habitId;
    archiveAuthorization = authorization;
  }

  @override
  Future<List<Habit>> listActiveFor(DateOnly date) async => const [];

  @override
  Future<List<Habit>> listOrdered() async => const [];

  @override
  Future<void> reorder(List<int> orderedHabitIds) async {}

  @override
  Future<void> update(Habit habit) async {}
}
