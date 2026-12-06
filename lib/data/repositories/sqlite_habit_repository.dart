import 'package:sqflite/sqflite.dart';

import '../../domain/entities/habit.dart';
import '../../domain/repositories/repository_contracts.dart';
import '../../domain/services/action_guard_service.dart';
import '../../domain/value_objects/date_only.dart';
import '../database_helper.dart';
import '../storage_exception.dart';

class SqliteHabitRepository implements HabitRepository {
  SqliteHabitRepository({
    required DatabaseHelper helper,
    required ActionGuardService guard,
  }) : _databaseHelper = helper,
       _actionGuardService = guard;

  final DatabaseHelper _databaseHelper;
  final ActionGuardService _actionGuardService;

  @override
  Future<List<Habit>> listOrdered() => _storageOperation(
    'list habits',
    () async {
      final db = await _databaseHelper.database;
      final rows = await db.query('habits', orderBy: 'order_index ASC, id ASC');
      return rows.map(_habitFromRow).toList(growable: false);
    },
  );

  @override
  Future<List<Habit>> listActiveFor(
    DateOnly date,
  ) => _storageOperation('list active habits', () async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      'habits',
      where:
          'created_date <= ? AND (archived_date IS NULL OR archived_date > ?)',
      whereArgs: [date.value, date.value],
      orderBy: 'order_index ASC, id ASC',
    );
    return rows.map(_habitFromRow).toList(growable: false);
  });

  @override
  Future<Habit> create(HabitDraft draft) =>
      _storageOperation('create habit', () async {
        final db = await _databaseHelper.database;
        final id = await db.insert('habits', {
          'name': draft.name,
          'order_index': draft.orderIndex,
          'created_date': draft.createdDate.value,
        });
        return Habit(
          id: id,
          name: draft.name,
          orderIndex: draft.orderIndex,
          createdDate: draft.createdDate.value,
        );
      });

  @override
  Future<void> update(Habit habit) =>
      _storageOperation('update habit', () async {
        final db = await _databaseHelper.database;
        final updated = await db.update(
          'habits',
          {'name': habit.name, 'order_index': habit.orderIndex},
          where: 'id = ?',
          whereArgs: [habit.id],
        );
        if (updated == 0) {
          throw RepositoryNotFoundException('Habit', habit.id);
        }
      });

  @override
  Future<void> reorder(List<int> orderedHabitIds) =>
      _storageOperation('reorder habits', () async {
        final db = await _databaseHelper.database;
        await db.transaction((txn) async {
          final activeRows = await txn.query(
            'habits',
            columns: ['id'],
            where: 'archived_date IS NULL',
            orderBy: 'order_index ASC, id ASC',
          );
          final activeIds = activeRows.map((row) => row['id']! as int).toList();
          if (orderedHabitIds.length != activeIds.length ||
              orderedHabitIds.toSet().length != activeIds.length ||
              !orderedHabitIds.toSet().containsAll(activeIds)) {
            throw ArgumentError.value(
              orderedHabitIds,
              'orderedHabitIds',
              'Must contain every active habit exactly once',
            );
          }
          for (var index = 0; index < orderedHabitIds.length; index++) {
            await txn.update(
              'habits',
              {'order_index': index},
              where: 'id = ? AND archived_date IS NULL',
              whereArgs: [orderedHabitIds[index]],
            );
          }
        });
      });

  @override
  Future<void> archive(
    int habitId,
    DateOnly archivedDate, {
    required ActionGuardResult authorization,
  }) async {
    if (!_actionGuardService.consumeAuthorization(
      authorization,
      action: ActionGuardService.archiveHabit,
    )) {
      throw const UnauthorizedDestructiveActionException(
        ActionGuardService.archiveHabit,
      );
    }

    await _storageOperation('archive habit', () async {
      final db = await _databaseHelper.database;
      await db.transaction((txn) async {
        final rows = await txn.query(
          'habits',
          columns: ['created_date', 'archived_date'],
          where: 'id = ?',
          whereArgs: [habitId],
          limit: 1,
        );
        if (rows.isEmpty) {
          throw RepositoryNotFoundException('Habit', habitId);
        }

        final current = rows.single;
        if (current['archived_date'] != null) {
          throw StateError('Habit is already archived');
        }
        final createdDate = DateOnly.parse(current['created_date']! as String);
        if (archivedDate.compareTo(createdDate) < 0) {
          throw ArgumentError.value(
            archivedDate,
            'archivedDate',
            'Archive date cannot be before the creation date',
          );
        }

        await txn.update(
          'habits',
          {'archived_date': archivedDate.value},
          where: 'id = ?',
          whereArgs: [habitId],
        );
      });
    });
  }

  Habit _habitFromRow(Map<String, Object?> row) => Habit(
    id: row['id']! as int,
    name: row['name']! as String,
    orderIndex: row['order_index']! as int,
    createdDate: row['created_date']! as String,
    archivedDate: row['archived_date'] as String?,
  );

  Future<T> _storageOperation<T>(
    String operation,
    Future<T> Function() work,
  ) async {
    try {
      return await work();
    } on DatabaseException catch (error) {
      throw StorageException(operation, error);
    }
  }
}
