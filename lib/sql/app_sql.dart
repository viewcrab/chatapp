import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// 数据库帮助类
/// 使用单例模式确保只有一个数据库实例:cite[5]:cite[9]
class AppSql {
  // 单例实例
  static final AppSql _instance = AppSql._internal();
  factory AppSql() => _instance;
  AppSql._internal();

  static Database? _database;
  final String _tableName = 'app_shops'; // 旧表（lmes，向后兼容保留）
  final String _favTableName = 'favorite_app'; // 常用应用表（NestJS 结构）

  /// 获取数据库实例:cite[5]:cite[9]
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// 初始化数据库:cite[1]:cite[2]:cite[6]
  Future<Database> _initDatabase() async {
    // 获取数据库路径:cite[3]:cite[5]
    String path = join(await getDatabasesPath(), 'app_shops.db');
    return await openDatabase(
      path,
      version: 2, // v2: 新增 favorite_app 表
      onCreate: _onCreate, // 数据库创建时的回调
      onUpgrade: _onUpgrade, // 升级回调
    );
  }

  /// 创建数据库表:cite[3]:cite[6]
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableName (
        INVS TEXT,
        ATTRIBUTE TEXT,
        PARENT_MODULE_NAME TEXT,
        APP_CATEGORY TEXT,
        FILE_DESC TEXT,
        FUNCTION_PATH TEXT NULL,
        FILE_NAME TEXT,
        SUPPORT_DEVICE TEXT,
        CLASS_NAME TEXT,
        FILE_VERSION TEXT,
        IS_FORCE_UPDATE TEXT,
        PARENT_MODULE_ID TEXT,
        PACKAGE_NAME TEXT,
        FILE_BODY TEXT,
        ID INTEGER PRIMARY KEY, -- 明确指定为主键，且非自增
        FILE_TYPE TEXT,
        FILE_IMAGE TEXT
      )
    ''');
    await _createFavoriteTable(db);
    print('数据库表 $_tableName / $_favTableName 创建成功');
  }

  /// 数据库升级回调
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v2：新增 favorite_app 表（IF NOT EXISTS 防止已存在报错）
      await _createFavoriteTable(db);
      print('升级：新增 $_favTableName 表');
    }
  }

  /// 创建常用应用表（NestJS 结构）
  Future<void> _createFavoriteTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_favTableName (
        app_id          TEXT PRIMARY KEY,  -- NestJS app.id
        app_code        TEXT,               -- 用于解压目录名
        app_name        TEXT,
        app_type        TEXT,               -- app / h5 / mini_program
        icon_file_id    TEXT,               -- 图标文件 id（拼接 perm-stream url）
        version         TEXT,               -- 本地记录的版本号
        access_url      TEXT,               -- 最新版本 accessUrl（缓存）
        package_file_id TEXT,               -- 最新版本 packageFileId（缓存）
        local_path      TEXT,               -- zip 解压后的本地目录（url 类型为空）
        create_time     INTEGER,
        update_time     INTEGER
      )
    ''');
  }

  /// 插入数据:cite[2]:cite[6]
  /// 由于ID非自增，需要确保传入的AppModule对象包含有效的ID
  Future<int> insertModule(Map<String, dynamic> module) async {
    final db = await database;

    final Map<String, dynamic> data = {
      "INVS": module['INVS'],
      "ATTRIBUTE": module['ATTRIBUTE'],
      "PARENT_MODULE_NAME": module['PARENT_MODULE_NAME'],
      "APP_CATEGORY": module['APP_CATEGORY'],
      "FILE_DESC": module['FILE_DESC'],
      "FUNCTION_PATH": module['FUNCTION_PATH'],
      "FILE_NAME": module['FILE_NAME'],
      "SUPPORT_DEVICE": module['SUPPORT_DEVICE'],
      "CLASS_NAME": module['CLASS_NAME'],
      "FILE_VERSION": module['FILE_VERSION'],
      "IS_FORCE_UPDATE": module['IS_FORCE_UPDATE'],
      "PARENT_MODULE_ID": module['PARENT_MODULE_ID'],
      "PACKAGE_NAME": module['PACKAGE_NAME'],
      "ID": module['ID'],
      "FILE_TYPE":  module['FILE_TYPE'],
      "FILE_BODY":  module['FILE_BODY'],
      "FILE_IMAGE":  module['FILE_IMAGE']
    };

    // 插入数据，conflictAlgorithm指定当ID冲突时的处理策略:cite[6]:cite[9]
    return await db.insert(
      _tableName,
      data,
      conflictAlgorithm: ConflictAlgorithm.replace, // 如果ID已存在则替换
    );
  }

  /// 查询所有数据:cite[2]:cite[9]
  Future<List<Map<String, dynamic>>> getAllModules() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(_tableName);
    return maps;
  }

  /// 根据ID查询特定数据:cite[4]:cite[8]
  Future<Map<String, dynamic>?> getModuleById(int id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: 'ID = ?', // 使用参数化查询防止SQL注入:cite[2]:cite[8]
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getModulesView(List<String> names) async {
    if (names.isEmpty) {
      return [];
    }

    final db = await database;

    // 创建占位符字符串，例如 "?,?,?,?"
    final placeholders = List.generate(names.length, (_) => 'PACKAGE_NAME LIKE ?').join(' OR ');

    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: placeholders, // 使用IN查询多个ID
      whereArgs: names.map((name) => '%$name%').toList(),
    );
    return maps;
  }

  /// 根据ID更新数据:cite[4]:cite[8]
  Future<int> updateModule(Map<String, dynamic> module) async {
    final db = await database;
    return await db.update(
      _tableName,
      module,
      where: 'ID = ?',
      whereArgs: [module['ID']], // 使用模块的ID作为更新条件
    );
  }

  /// 根据ID删除数据:cite[4]:cite[8]
  Future<int> deleteModule(int id) async {
    final db = await database;
    return await db.delete(
      _tableName,
      where: 'ID = ?',
      whereArgs: [id],
    );
  }

  /// 删除整个表（谨慎使用）:cite[5]
  Future<int> deleteAllModules() async {
    final db = await database;
    return await db.delete(_tableName);
  }

  /// 关闭数据库连接:cite[2]:cite[5]
  Future<void> close() async {
    final db = await database;
    await db.close();
  }

  // ============================ 常用应用表 favorite_app ============================

  /// 查询全部常用应用
  Future<List<Map<String, dynamic>>> getFavorites() async {
    final db = await database;
    return await db.query(
      _favTableName,
      orderBy: 'update_time DESC',
    );
  }

  /// 根据 app_id 查询单个常用应用
  Future<Map<String, dynamic>?> getFavoriteByAppId(String appId) async {
    final db = await database;
    final maps = await db.query(
      _favTableName,
      where: 'app_id = ?',
      whereArgs: [appId],
      limit: 1,
    );
    return maps.isNotEmpty ? maps.first : null;
  }

  /// 插入/替换常用应用（添加到常用）
  /// 传入字段：app_id, app_code, app_name, app_type, icon_file_id,
  ///          version, access_url, package_file_id, local_path
  Future<int> insertFavorite(Map<String, dynamic> fav) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final data = {
      'app_id': fav['app_id'],
      'app_code': fav['app_code'],
      'app_name': fav['app_name'],
      'app_type': fav['app_type'],
      'icon_file_id': fav['icon_file_id'],
      'version': fav['version'],
      'access_url': fav['access_url'],
      'package_file_id': fav['package_file_id'],
      'local_path': fav['local_path'],
      'create_time': fav['create_time'] ?? now,
      'update_time': now,
    };
    return await db.insert(
      _favTableName,
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 删除常用应用（从常用移除）
  Future<int> deleteFavorite(String appId) async {
    final db = await database;
    return await db.delete(
      _favTableName,
      where: 'app_id = ?',
      whereArgs: [appId],
    );
  }

  /// 更新常用应用的版本信息（下载/打开后回写）
  Future<int> updateFavoriteVersion(
    String appId,
    String version, {
    String? accessUrl,
    String? packageFileId,
    String? localPath,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final data = <String, dynamic>{
      'version': version,
      'update_time': now,
    };
    if (accessUrl != null) data['access_url'] = accessUrl;
    if (packageFileId != null) data['package_file_id'] = packageFileId;
    if (localPath != null) data['local_path'] = localPath;
    return await db.update(
      _favTableName,
      data,
      where: 'app_id = ?',
      whereArgs: [appId],
    );
  }

  /// 更新常用应用的本地解压路径
  Future<int> updateFavoriteLocalPath(String appId, String localPath) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return await db.update(
      _favTableName,
      {
        'local_path': localPath,
        'update_time': now,
      },
      where: 'app_id = ?',
      whereArgs: [appId],
    );
  }
}

/**
 *
 * // 创建一个AppModule对象
    AppModule newModule = AppModule(
    parentModuleName: "STOCK",
    appCategory: "LOCAL_VUE",
    fileDesc: "VMI库存盘点",
    functionPath: null,
    fileName: "VMI库存盘点",
    supportDevice: "phone",
    className: "/inventoryCheck.html",
    fileVersion: "38",
    isForceUpdate: "N",
    parentModuleId: "STOCK",
    packageName: "/inventoryCheck.html",
    id: 371, // 明确指定ID
    fileType: "LOCAL_VUE",
    fileImage: "https://oss-cn-uat.midea.com:17443/userDownload/AAB1DF7B2DFF4A5DA2AAC17AE8EEDEC7/meswms_uat_oss/VMI%E5%BA%93%E5%AD%98%E7%9B%98%E7%82%B9_1698049091043.png?certification=v183812307fab438575f5fe4263c7f30afa1",
    );

    // 使用数据库帮助类
    AppSql dbHelper = AppSql();

    // 插入数据
    await dbHelper.insertModule(newModule);

    // 查询所有数据
    List<AppModule> allModules = await dbHelper.getAllModules();
    print('所有模块: $allModules');

    // 根据ID查询
    AppModule? module = await dbHelper.getModuleById(371);
    if (module != null) {
    print('找到模块: ${module.fileName}');
    }

    // 更新数据（假设要修改文件版本）
    AppModule updatedModule = AppModule(
    // ... 其他字段不变
    fileVersion: "39", // 更新版本号
    id: 371, // ID必须保持不变
    // ... 其他字段
    );
    await dbHelper.updateModule(updatedModule);

    // 删除数据
    await dbHelper.deleteModule(371);
 */