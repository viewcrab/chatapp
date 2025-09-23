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
  final String _tableName = 'app_shops'; // 表名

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
      version: 1, // 版本号
      onCreate: _onCreate, // 数据库创建时的回调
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
    print('数据库表 $_tableName 创建成功');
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