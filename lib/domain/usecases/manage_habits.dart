import '../entities/habit.dart';
import '../repositories/repository_contracts.dart';
import '../services/action_guard_service.dart';
import '../value_objects/date_only.dart';

/// Coordina las operaciones de administración de hábitos mediante el contrato
/// de persistencia, y exige autorización humana antes de archivar uno.
class ManageHabits {
  const ManageHabits({required this.repository, required this.actionGuard});

  final HabitRepository repository;
  final ActionGuardService actionGuard;

  Future<Habit> create({
    required String name,
    required DateOnly createdDate,
    required int orderIndex,
  }) => repository.create(
    HabitDraft(name: name, createdDate: createdDate, orderIndex: orderIndex),
  );

  Future<void> rename(Habit habit, String name) => repository.update(
    Habit(
      id: habit.id,
      name: name,
      orderIndex: habit.orderIndex,
      createdDate: habit.createdDate,
    ),
  );

  Future<void> reorder(List<int> orderedHabitIds) =>
      repository.reorder(orderedHabitIds);

  Future<bool> archive({
    required int habitId,
    required DateOnly archivedDate,
    required bool confirmed,
  }) async {
    final authorization = actionGuard.evaluate(
      action: ActionGuardService.archiveHabit,
      confirmed: confirmed,
      impact: ActionGuardImpact.habitArchivedHistoryRetained,
    );
    if (!authorization.authorized) return false;
    await repository.archive(
      habitId,
      archivedDate,
      authorization: authorization,
    );
    return true;
  }
}
