import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path;

/// 打开跨平台数据库
///
/// Web 端的 databaseFactory 已在 main.dart 通过 initSqfliteWebFactory()
/// 设置为 databaseFactoryFfiWeb（基于 SQLite WASM + IndexedDB），
/// 这里直接使用全局 databaseFactory 即可，避免直接导入 sqflite_common_ffi_web
/// （该包含 dart:js_interop 等 Web 专用代码，直接导入会导致 Android 编译失败）。
Future<Database> openCrossPlatformDatabase() async {
  String dbPath;

  if (kIsWeb) {
    // Web：databaseFactory 已设为 ffi_web，dbPath 作为 IndexedDB 中的数据库名
    dbPath = 'my_web_db.db';
  } else {
    // 移动/桌面：getDatabasesPath 返回各平台默认的数据库目录
    final documentsDirectory = await getDatabasesPath();
    dbPath = path.join(documentsDirectory, 'app.db');
  }

  return databaseFactory.openDatabase(dbPath);
}
