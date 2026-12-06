import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/database_helper.dart';
import 'package:habit_tracker/data/repositories/sqlite_habit_repository.dart';
import 'package:habit_tracker/data/repositories/sqlite_track_repository.dart';
import 'package:habit_tracker/data/storage_exception.dart';
import 'package:habit_tracker/domain/entities/daily_objective.dart';
import 'package:habit_tracker/domain/entities/daily_track.dart';
import 'package:habit_tracker/domain/entities/habit_log.dart';
import 'package:habit_tracker/domain/repositories/repository_contracts.dart';
import 'package:habit_tracker/domain/services/action_guard_service.dart';
import 'package:habit_tracker/domain/value_objects/date_only.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper databaseHelper;
  late ActionGuardService actionGuard;
  late SqliteHabitRepository habitRepository;
  late SqliteTrackRepository trackRepository;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    databaseHelper = DatabaseHelper.inMemory(
      factory: databaseFactoryFfi,
      clock: () => DateTime(2025, 1, 1),
    );
    actionGuard = ActionGuardService();
    habitRepository = SqliteHabitRepository(
      helper: databaseHelper,
      guard: actionGuard,
    );
    trackRepository = SqliteTrackRepository(
      helper: databaseHelper,
      guard: actionGuard,
    );
  });

  tearDown(() => databaseHelper.close());

  test('creates schema, seeds seven habits and persists new habits', () async {
    final db = await databaseHelper.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final tableNames = tables.map((row) => row['name']).toSet();
    expect(
      tableNames,
      containsAll(['habits', 'daily_tracks', 'habit_logs', 'daily_objectives']),
    );

    final habits = await habitRepository.listOrdered();
    expect(habits, hasLength(7));
    expect(habits.map((habit) => habit.orderIndex), [0, 1, 2, 3, 4, 5, 6]);
    expect(habits.every((habit) => habit.createdDate == '2025-01-01'), isTrue);

    final created = await habitRepository.create(
      HabitDraft(
        name: 'Escribir un diario',
        createdDate: DateOnly(2025, 1, 2),
        orderIndex: 7,
      ),
    );
    expect(created.id, greaterThan(0));
    expect(created.name, 'Escribir un diario');
    expect(
      (await habitRepository.listActiveFor(DateOnly(2025, 1, 1)))
          .map((habit) => habit.id),
      isNot(contains(created.id)),
    );
  });

  test(
    'reorders every active habit atomically and normalizes its position',
    () async {
      final active = await habitRepository.listActiveFor(DateOnly(2025, 1, 1));
      final reversedIds = active.reversed.map((habit) => habit.id).toList();

      await habitRepository.reorder(reversedIds);

      final reordered = await habitRepository.listActiveFor(
        DateOnly(2025, 1, 1),
      );
      expect(reordered.map((habit) => habit.id), reversedIds);
      expect(reordered.map((habit) => habit.orderIndex), [0, 1, 2, 3, 4, 5, 6]);
    },
  );

  test('upserts a date once and keeps its child rows consistent', () async {
    final habitId = (await habitRepository.listOrdered()).first.id;
    final snapshot = _snapshot(
      '2025-01-10',
      habitId: habitId,
      completed: true,
      objectives: [
        DailyObjective(id: 0, text: 'Terminar lectura', isCompleted: true),
      ],
    );

    final inserted = await trackRepository.upsertDailyTrack(snapshot);
    final retry = await trackRepository.upsertDailyTrack(snapshot);
    final conflict = await trackRepository.upsertDailyTrack(
      _snapshot('2025-01-10', habitId: habitId, completed: false),
    );

    expect(inserted.status, UpsertStatus.inserted);
    expect(retry.status, UpsertStatus.unchanged);
    expect(conflict.status, UpsertStatus.dateAlreadyExists);
    final db = await databaseHelper.database;
    expect(await db.rawQuery('SELECT id FROM daily_tracks'), hasLength(1));
    expect(await db.rawQuery('SELECT id FROM habit_logs'), hasLength(1));
    expect(await db.rawQuery('SELECT id FROM daily_objectives'), hasLength(1));
    await expectLater(
      db.insert('daily_tracks', {'date': '2025-01-10'}),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      db.insert('daily_tracks', {'date': '2025-1-10'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test(
    'replaces an existing date only with a one-use guard authorization',
    () async {
      final habitId = (await habitRepository.listOrdered()).first.id;
      await trackRepository.upsertDailyTrack(
        _snapshot('2025-01-11', habitId: habitId, completed: false),
      );

      final authorization = actionGuard.evaluate(
        action: ActionGuardService.overwriteDailyTrack,
        confirmed: true,
        impact: ActionGuardImpact.dailyTrackAndRelatedRecordsReplaced,
      );
      final result = await trackRepository.upsertDailyTrack(
        _snapshot(
          '2025-01-11',
          habitId: habitId,
          completed: true,
          objectives: [
            DailyObjective(text: 'Objetivo nuevo', isCompleted: false),
          ],
        ),
        existingDatePolicy: ExistingDatePolicy.replaceConfirmed,
        authorization: authorization,
      );

      expect(result.status, UpsertStatus.replaced);
      final saved = await trackRepository.getByDate(DateOnly(2025, 1, 11));
      expect(saved!.habitLogs.single.isCompleted, isTrue);
      expect(saved.objectives.single.text, 'Objetivo nuevo');
      await expectLater(
        trackRepository.upsertDailyTrack(
          _snapshot('2025-01-11', habitId: habitId, completed: false),
          existingDatePolicy: ExistingDatePolicy.replaceConfirmed,
          authorization: authorization,
        ),
        throwsA(isA<UnauthorizedDestructiveActionException>()),
      );
    },
  );

  test('queries a date range in order with monthly summaries', () async {
    final habitId = (await habitRepository.listOrdered()).first.id;
    await trackRepository.upsertDailyTrack(
      _snapshot('2025-01-03', habitId: habitId, completed: true),
    );
    await trackRepository.upsertDailyTrack(
      _snapshot(
        '2025-01-20',
        habitId: habitId,
        completed: false,
        objectives: [DailyObjective(text: 'Objetivo de enero')],
      ),
    );
    await trackRepository.upsertDailyTrack(
      _snapshot('2025-02-01', habitId: habitId, completed: true),
    );

    final month = await trackRepository.getBetween(
      DateOnly(2025, 1, 1),
      DateOnly(2025, 1, 31),
    );
    expect(month.map((summary) => summary.date.value), [
      '2025-01-03',
      '2025-01-20',
    ]);
    expect(month.map((summary) => summary.completedHabitCount), [1, 0]);
    expect(month.last.objectiveCount, 1);
  });

  test(
    'deletes a track and cascades its children only after authorization',
    () async {
      final habitId = (await habitRepository.listOrdered()).first.id;
      await trackRepository.upsertDailyTrack(
        _snapshot(
          '2025-01-12',
          habitId: habitId,
          completed: true,
          objectives: [DailyObjective(text: 'Objetivo de prueba')],
        ),
      );
      final date = DateOnly(2025, 1, 12);

      final denied = actionGuard.evaluate(
        action: ActionGuardService.deleteDailyTrack,
        confirmed: false,
        impact: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
      );
      await expectLater(
        trackRepository.deleteDailyTrack(date, authorization: denied),
        throwsA(isA<UnauthorizedDestructiveActionException>()),
      );
      expect(await trackRepository.getByDate(date), isNotNull);

      final approved = actionGuard.evaluate(
        action: ActionGuardService.deleteDailyTrack,
        confirmed: true,
        impact: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
      );
      await trackRepository.deleteDailyTrack(date, authorization: approved);
      expect(await trackRepository.getByDate(date), isNull);

      final db = await databaseHelper.database;
      expect(await db.rawQuery('SELECT id FROM habit_logs'), isEmpty);
      expect(await db.rawQuery('SELECT id FROM daily_objectives'), isEmpty);
    },
  );

  test(
    'archives a habit only after authorization and preserves its history',
    () async {
      final habit = (await habitRepository.listOrdered()).first;
      final denied = actionGuard.evaluate(
        action: ActionGuardService.archiveHabit,
        confirmed: false,
        impact: ActionGuardImpact.habitArchivedHistoryRetained,
      );
      await expectLater(
        habitRepository.archive(
          habit.id,
          DateOnly(2025, 1, 5),
          authorization: denied,
        ),
        throwsA(isA<UnauthorizedDestructiveActionException>()),
      );

      final approved = actionGuard.evaluate(
        action: ActionGuardService.archiveHabit,
        confirmed: true,
        impact: ActionGuardImpact.habitArchivedHistoryRetained,
      );
      await habitRepository.archive(
        habit.id,
        DateOnly(2025, 1, 5),
        authorization: approved,
      );
      expect(
        (await habitRepository.listActiveFor(DateOnly(2025, 1, 4)))
            .map((item) => item.id),
        contains(habit.id),
      );
      expect(
        (await habitRepository.listActiveFor(DateOnly(2025, 1, 5)))
            .map((item) => item.id),
        isNot(contains(habit.id)),
      );
      expect(
        (await habitRepository.listOrdered()).map((item) => item.id),
        contains(habit.id),
      );
    },
  );

  test(
    'rolls back the whole upsert if a child row violates a foreign key',
    () async {
      await expectLater(
        trackRepository.upsertDailyTrack(
          _snapshot('2025-01-13', habitId: 999999, completed: true),
        ),
        throwsA(isA<StorageException>()),
      );
      expect(await trackRepository.getByDate(DateOnly(2025, 1, 13)), isNull);
    },
  );
}

DailyTrackSnapshot _snapshot(
  String date, {
  required int habitId,
  required bool completed,
  List<DailyObjective> objectives = const [],
}) => DailyTrackSnapshot(
  track: DailyTrack(
    date: date,
    habitLogs: [HabitLog(habitId: habitId, isCompleted: completed)],
    objectives: objectives,
  ),
);
