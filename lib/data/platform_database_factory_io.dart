import 'dart:io';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show DatabaseFactory, databaseFactory;
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;

Future<DatabaseFactory> platformDatabaseFactory() async {
  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux) {
    return sqfliteDatabaseFactoryFfi;
  }
  return databaseFactory;
}

Future<String> resolvePlatformDatabasePath(String databaseName) async {
  final appDirectory = await getApplicationSupportDirectory();
  final databaseDirectory = Directory(p.join(appDirectory.path, 'databases'));
  await databaseDirectory.create(recursive: true);
  return p.join(databaseDirectory.path, databaseName);
}
