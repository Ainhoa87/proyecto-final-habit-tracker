import 'package:sqflite/sqflite.dart' show DatabaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWebNoWebWorker;

Future<DatabaseFactory> platformDatabaseFactory() async =>
    databaseFactoryFfiWebNoWebWorker;

Future<String> resolvePlatformDatabasePath(String databaseName) async =>
    databaseName;
