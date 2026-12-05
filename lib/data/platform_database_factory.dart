import 'package:sqflite/sqflite.dart' show DatabaseFactory;

import 'platform_database_factory_stub.dart'
    if (dart.library.io) 'platform_database_factory_io.dart'
    if (dart.library.js_interop) 'platform_database_factory_web.dart'
    as impl;

Future<DatabaseFactory> platformDatabaseFactory() =>
    impl.platformDatabaseFactory();

Future<String> resolvePlatformDatabasePath(String databaseName) =>
    impl.resolvePlatformDatabasePath(databaseName);
