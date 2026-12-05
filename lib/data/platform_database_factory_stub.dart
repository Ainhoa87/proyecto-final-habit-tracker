import 'package:sqflite/sqflite.dart' show DatabaseFactory, databaseFactory;

Future<DatabaseFactory> platformDatabaseFactory() async => databaseFactory;

Future<String> resolvePlatformDatabasePath(String databaseName) async =>
    databaseName;
