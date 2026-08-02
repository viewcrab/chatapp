import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Web 平台：改用 sqflite_common_ffi_web（基于 SQLite WASM + IndexedDB）
/// sqflite 原生插件不支持 Web，必须切换 databaseFactory
void initSqfliteWebFactory() {
  databaseFactory = databaseFactoryFfiWeb;
}
