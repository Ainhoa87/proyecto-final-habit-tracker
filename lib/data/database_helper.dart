import 'package:sqflite/sqflite.dart';

import '../domain/value_objects/date_only.dart';
import 'platform_database_factory.dart';
import 'storage_exception.dart';

class DatabaseHelper {
  DatabaseHelper({
    String? path,
    DatabaseFactory? factory,
    DateTime Function()? clock,
  }) : _path = path ?? databaseName,
       _databaseFactory = factory,
       _clock = clock ?? DateTime.now;

  DatabaseHelper.inMemory({
    DatabaseFactory? factory,
    DateTime Function()? clock,
  }) : this(path: inMemoryDatabasePath, factory: factory, clock: clock);

  static const databaseName = 'habit_tracker.db';
  static const schemaVersion = 1;

  static const initialHabits = <String>[
    'Beber agua',
    'Hacer ejercicio',
    'Leer',
    'Meditar',
    'Dormir bien',
    'Caminar',
    'Planificar el día',
  ];

  final String _path;
  final DatabaseFactory? _databaseFactory;
  final DateTime Function() _clock;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;

    try {
      final usesDefaultStorage =
          _databaseFactory == null && _path == databaseName;
      final factory = _databaseFactory ?? await platformDatabaseFactory();
      final path = usesDefaultStorage
          ? await resolvePlatformDatabasePath(_path)
          : _path;
      final opened = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: schemaVersion,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: _createSchema,
          onUpgrade: _upgradeSchema,
          onOpen: _seedIfEmpty,
        ),
      );
      _database = opened;
      return opened;
    } catch (error) {
      throw StorageException('open database', error);
    }
  }

  Future<void> close() async {
    final current = _database;
    _database = null;
    if (current != null && current.isOpen) await current.close();
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE habits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 100),
        order_index INTEGER NOT NULL DEFAULT 0,
        created_date TEXT NOT NULL
          CHECK (created_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        archived_date TEXT
          CHECK (archived_date IS NULL OR archived_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        CHECK (archived_date IS NULL OR archived_date >= created_date)
      )
    ''');
    await db.execute('''
      CREATE TABLE daily_tracks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL UNIQUE
          CHECK (date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]')
      )
    ''');
    await db.execute('''
      CREATE TABLE habit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        daily_track_id INTEGER NOT NULL,
        habit_id INTEGER NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
        UNIQUE (daily_track_id, habit_id),
        FOREIGN KEY (daily_track_id) REFERENCES daily_tracks(id) ON DELETE CASCADE,
        FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE TABLE daily_objectives (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        daily_track_id INTEGER NOT NULL,
        text TEXT NOT NULL CHECK (length(trim(text)) BETWEEN 1 AND 100),
        is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
        FOREIGN KEY (daily_track_id) REFERENCES daily_tracks(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX habits_order_index_idx ON habits(order_index, id)',
    );
    await db.execute(
      'CREATE INDEX habit_logs_habit_id_idx ON habit_logs(habit_id)',
    );
    await db.execute(
      'CREATE INDEX daily_objectives_track_id_idx '
      'ON daily_objectives(daily_track_id)',
    );
    await _seedIfEmpty(db);
  }

  Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Future schema changes belong here as incremental migrations. Existing
    // daily tracks and their history must be preserved by every migration.
  }

  Future<void> _seedIfEmpty(DatabaseExecutor db) async {
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM habits'),
        ) ??
        0;
    if (count != 0) return;

    final now = _clock();
    final createdDate = DateOnly(now.year, now.month, now.day).value;
    for (var index = 0; index < initialHabits.length; index++) {
      await db.insert('habits', {
        'name': initialHabits[index],
        'order_index': index,
        'created_date': createdDate,
      });
    }
  }
}
