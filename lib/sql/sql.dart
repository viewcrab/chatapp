import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path;
import 'dart:io' show Platform;

Future<Database> openCrossPlatformDatabase() async {
  String dbPath;
  DatabaseFactory factory;

  if (kIsWeb) {
    // Web平台
    factory = databaseFactoryFfiWeb;
    dbPath = 'my_web_db.db';
  } else {
    // 非Web平台
    factory = databaseFactory;
    final documentsDirectory = await getDatabasesPath();

    if (Platform.isAndroid || Platform.isIOS) {
      dbPath = path.join(documentsDirectory, 'mobile_app.db');
    } else if (Platform.isWindows) {
      dbPath = path.join(documentsDirectory, 'windows_app.db');
    } else if (Platform.isMacOS) {
      dbPath = path.join(documentsDirectory, 'macos_app.db');
    } else if (Platform.isLinux) {
      dbPath = path.join(documentsDirectory, 'linux_app.db');
    } else {
      dbPath = path.join(documentsDirectory, 'default_app.db');
    }
  }

  return factory.openDatabase(dbPath);
}
