import 'package:sqflite/sqflite.dart';

import '../../domain/entities/daily_objective.dart';
import '../../domain/entities/daily_track.dart';
import '../../domain/entities/habit_log.dart';
import '../../domain/repositories/repository_contracts.dart';
import '../../domain/services/action_guard_service.dart';
import '../../domain/value_objects/date_only.dart';
import '../database_helper.dart';
import '../storage_exception.dart';

class SqliteTrackRepository implements DailyTrackRepository {
  SqliteTrackRepository({
    required DatabaseHelper helper,
    required ActionGuardService guard,
  }) : _databaseHelper = helper,
       _actionGuardService = guard;

  final DatabaseHelper _databaseHelper;
  final ActionGuardService _actionGuardService;

  @override
  Future<DailyTrackSnapshot?> getByDate(DateOnly date) =>
      _storageOperation('get daily track', () async {
        final db = await _databaseHelper.database;
        final rows = await db.query(
          'daily_tracks',
          where: 'date = ?',
          whereArgs: [date.value],
          limit: 1,
        );
        if (rows.isEmpty) return null;
        return _snapshotForTrack(db, rows.single);
      });

  @override
  Future<List<DailyTrackSummary>> getBetween(DateOnly start, DateOnly end) {
    if (start.compareTo(end) > 0) {
      throw ArgumentError.value(end, 'end', 'End date must not precede start');
    }
    return _storageOperation('list daily tracks', () async {
      final db = await _databaseHelper.database;
      final rows = await db.rawQuery(
        '''
          SELECT d.id,
                 d.date,
                 (SELECT COUNT(*) FROM habit_logs h
                    WHERE h.daily_track_id = d.id AND h.is_completed = 1)
                   AS completed_habit_count,
                 (SELECT COUNT(*) FROM daily_objectives o
                    WHERE o.daily_track_id = d.id) AS objective_count
          FROM daily_tracks d
          WHERE d.date >= ? AND d.date <= ?
          ORDER BY d.date ASC
          ''',
        [start.value, end.value],
      );
      return rows
          .map(
            (row) => DailyTrackSummary(
              id: row['id']! as int,
              date: DateOnly.parse(row['date']! as String),
              completedHabitCount: row['completed_habit_count']! as int,
              objectiveCount: row['objective_count']! as int,
            ),
          )
          .toList(growable: false);
    });
  }

  @override
  Future<UpsertResult> upsertByDate(
    DailyTrackSnapshot snapshot, {
    required ExistingDatePolicy existingDatePolicy,
    ActionGuardResult? authorization,
  }) {
    final normalized = DailyTrackSnapshot(track: snapshot.track);
    _validateSnapshot(normalized);
    return _storageOperation('upsert daily track', () async {
      final db = await _databaseHelper.database;
      return db.transaction((txn) async {
        final existingRows = await txn.query(
          'daily_tracks',
          where: 'date = ?',
          whereArgs: [normalized.date.value],
          limit: 1,
        );

        if (existingRows.isNotEmpty) {
          final existing = await _snapshotForTrack(txn, existingRows.single);
          final trackId = existing.track.id;
          if (_sameContents(existing, normalized)) {
            return UpsertResult(
              status: UpsertStatus.unchanged,
              trackId: trackId,
            );
          }
          if (existingDatePolicy == ExistingDatePolicy.preserveExisting) {
            return UpsertResult(
              status: UpsertStatus.dateAlreadyExists,
              trackId: trackId,
            );
          }
          if (authorization == null ||
              !_actionGuardService.consumeAuthorization(
                authorization,
                action: ActionGuardService.overwriteDailyTrack,
              )) {
            throw const UnauthorizedDestructiveActionException(
              ActionGuardService.overwriteDailyTrack,
            );
          }

          await txn.delete(
            'habit_logs',
            where: 'daily_track_id = ?',
            whereArgs: [trackId],
          );
          await txn.delete(
            'daily_objectives',
            where: 'daily_track_id = ?',
            whereArgs: [trackId],
          );
          await _insertContents(txn, trackId, normalized);
          return UpsertResult(status: UpsertStatus.replaced, trackId: trackId);
        }

        final trackId = await txn.insert('daily_tracks', {
          'date': normalized.date.value,
        });
        await _insertContents(txn, trackId, normalized);
        return UpsertResult(status: UpsertStatus.inserted, trackId: trackId);
      });
    });
  }

  /// Convenience name for callers that describe this operation as a daily upsert.
  Future<UpsertResult> upsertDailyTrack(
    DailyTrackSnapshot snapshot, {
    ExistingDatePolicy existingDatePolicy = ExistingDatePolicy.preserveExisting,
    ActionGuardResult? authorization,
  }) => upsertByDate(
    snapshot,
    existingDatePolicy: existingDatePolicy,
    authorization: authorization,
  );

  @override
  Future<void> deleteByDate(
    DateOnly date, {
    required ActionGuardResult authorization,
  }) async {
    if (!_actionGuardService.consumeAuthorization(
      authorization,
      action: ActionGuardService.deleteDailyTrack,
    )) {
      throw const UnauthorizedDestructiveActionException(
        ActionGuardService.deleteDailyTrack,
      );
    }

    await _storageOperation('delete daily track', () async {
      final db = await _databaseHelper.database;
      await db.transaction((txn) async {
        await txn.delete(
          'daily_tracks',
          where: 'date = ?',
          whereArgs: [date.value],
        );
      });
    });
  }

  Future<void> deleteDailyTrack(
    DateOnly date, {
    required ActionGuardResult authorization,
  }) => deleteByDate(date, authorization: authorization);

  Future<DailyTrackSnapshot> _snapshotForTrack(
    DatabaseExecutor db,
    Map<String, Object?> trackRow,
  ) async {
    final trackId = trackRow['id']! as int;
    final logRows = await db.query(
      'habit_logs',
      where: 'daily_track_id = ?',
      whereArgs: [trackId],
      orderBy: 'habit_id ASC',
    );
    final objectiveRows = await db.query(
      'daily_objectives',
      where: 'daily_track_id = ?',
      whereArgs: [trackId],
      orderBy: 'id ASC',
    );
    final logs = logRows
        .map(
          (row) => HabitLog(
            id: row['id']! as int,
            habitId: row['habit_id']! as int,
            isCompleted: _asBool(row['is_completed']),
          ),
        )
        .toList(growable: false);
    final objectives = objectiveRows
        .map(
          (row) => DailyObjective.createValidated(
            id: row['id']! as int,
            text: row['text']! as String,
            isCompleted: _asBool(row['is_completed']),
          ),
        )
        .toList(growable: false);
    return DailyTrackSnapshot(
      track: DailyTrack(
        id: trackId,
        date: DateOnly.parse(trackRow['date']! as String).value,
        habitLogs: logs,
        objectives: objectives,
      ),
    );
  }

  Future<void> _insertContents(
    DatabaseExecutor txn,
    int trackId,
    DailyTrackSnapshot snapshot,
  ) async {
    for (final log in snapshot.habitLogs) {
      await txn.insert('habit_logs', {
        'daily_track_id': trackId,
        'habit_id': log.habitId,
        'is_completed': log.isCompleted ? 1 : 0,
      });
    }
    for (final objective in snapshot.objectives) {
      await txn.insert('daily_objectives', {
        'daily_track_id': trackId,
        'text': objective.text,
        'is_completed': objective.isCompleted ? 1 : 0,
      });
    }
  }

  void _validateSnapshot(DailyTrackSnapshot snapshot) {
    final habitIds = <int>{};
    for (final log in snapshot.habitLogs) {
      if (log.habitId <= 0 || !habitIds.add(log.habitId)) {
        throw ArgumentError.value(
          log.habitId,
          'habitId',
          'A track must contain at most one log for each persisted habit',
        );
      }
    }
    for (final objective in snapshot.objectives) {
      if (!objective.isValid) {
        throw ArgumentError.value(
          objective.text,
          'objective.text',
          'Objective text must contain 1 to 100 characters',
        );
      }
    }
  }

  bool _sameContents(DailyTrackSnapshot left, DailyTrackSnapshot right) {
    if (left.date != right.date ||
        left.habitLogs.length != right.habitLogs.length ||
        left.objectives.length != right.objectives.length) {
      return false;
    }

    final leftLogs = {
      for (final log in left.habitLogs) log.habitId: log.isCompleted,
    };
    final rightLogs = {
      for (final log in right.habitLogs) log.habitId: log.isCompleted,
    };
    if (leftLogs.length != rightLogs.length) return false;
    for (final entry in leftLogs.entries) {
      if (rightLogs[entry.key] != entry.value) return false;
    }

    for (var index = 0; index < left.objectives.length; index++) {
      final a = left.objectives[index];
      final b = right.objectives[index];
      if (a.text != b.text || a.isCompleted != b.isCompleted) return false;
    }
    return true;
  }

  bool _asBool(Object? value) => value == 1;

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
