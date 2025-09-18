import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// 应用模块数据模型
/// 对应数据库中的 app_modules 表
class AppModule {
  final String parentModuleName;
  final String appCategory;
  final String fileDesc;
  final String? functionPath; // 可为空
  final String fileName;
  final String supportDevice;
  final String className;
  final String fileVersion;
  final String isForceUpdate;
  final String parentModuleId;
  final String packageName;
  final int id; // 非自增主键，由外部传入
  final String fileType;
  final String fileImage;

  AppModule({
    required this.parentModuleName,
    required this.appCategory,
    required this.fileDesc,
    this.functionPath,
    required this.fileName,
    required this.supportDevice,
    required this.className,
    required this.fileVersion,
    required this.isForceUpdate,
    required this.parentModuleId,
    required this.packageName,
    required this.id, // 必须传入ID
    required this.fileType,
    required this.fileImage,
  });

  /// 将对象转换为Map，用于数据库操作
  Map<String, dynamic> toMap() {
    return {
      'PARENT_MODULE_NAME': parentModuleName,
      'APP_CATEGORY': appCategory,
      'FILE_DESC': fileDesc,
      'FUNCTION_PATH': functionPath,
      'FILE_NAME': fileName,
      'SUPPORT_DEVICE': supportDevice,
      'CLASS_NAME': className,
      'FILE_VERSION': fileVersion,
      'IS_FORCE_UPDATE': isForceUpdate,
      'PARENT_MODULE_ID': parentModuleId,
      'PACKAGE_NAME': packageName,
      'ID': id, // 明确指定ID
      'FILE_TYPE': fileType,
      'FILE_IMAGE': fileImage,
    };
  }

  /// 从Map创建对象
  factory AppModule.fromMap(Map<String, dynamic> map) {
    return AppModule(
      parentModuleName: map['PARENT_MODULE_NAME'],
      appCategory: map['APP_CATEGORY'],
      fileDesc: map['FILE_DESC'],
      functionPath: map['FUNCTION_PATH'],
      fileName: map['FILE_NAME'],
      supportDevice: map['SUPPORT_DEVICE'],
      className: map['CLASS_NAME'],
      fileVersion: map['FILE_VERSION'],
      isForceUpdate: map['IS_FORCE_UPDATE'],
      parentModuleId: map['PARENT_MODULE_ID'],
      packageName: map['PACKAGE_NAME'],
      id: map['ID'], // 从map中获取ID
      fileType: map['FILE_TYPE'],
      fileImage: map['FILE_IMAGE'],
    );
  }

  @override
  String toString() {
    return 'AppModule{fileName: $fileName, id: $id}';
  }
}

/// 数据库帮助类
/// 使用单例模式确保只有一个数据库实例:cite[5]:cite[9]
class DatabaseHelper {
  // 单例实例
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;
  final String _tableName = 'app_modules'; // 表名

  /// 获取数据库实例:cite[5]:cite[9]
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// 初始化数据库:cite[1]:cite[2]:cite[6]
  Future<Database> _initDatabase() async {
    // 获取数据库路径:cite[3]:cite[5]
    String path = join(await getDatabasesPath(), 'app_modules.db');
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
        ID INTEGER PRIMARY KEY, -- 明确指定为主键，且非自增
        FILE_TYPE TEXT,
        FILE_IMAGE TEXT
      )
    ''');
    print('数据库表 $_tableName 创建成功');
  }

  /// 插入数据:cite[2]:cite[6]
  /// 由于ID非自增，需要确保传入的AppModule对象包含有效的ID
  Future<int> insertModule(AppModule module) async {
    final db = await database;

    // 插入数据，conflictAlgorithm指定当ID冲突时的处理策略:cite[6]:cite[9]
    return await db.insert(
      _tableName,
      module.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace, // 如果ID已存在则替换
    );
  }

  /// 查询所有数据:cite[2]:cite[9]
  Future<List<AppModule>> getAllModules() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(_tableName);
    return List.generate(maps.length, (i) {
      return AppModule.fromMap(maps[i]);
    });
  }

  /// 根据ID查询特定数据:cite[4]:cite[8]
  Future<AppModule?> getModuleById(int id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: 'ID = ?', // 使用参数化查询防止SQL注入:cite[2]:cite[8]
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return AppModule.fromMap(maps.first);
    }
    return null;
  }

  /// 根据ID更新数据:cite[4]:cite[8]
  Future<int> updateModule(AppModule module) async {
    final db = await database;
    return await db.update(
      _tableName,
      module.toMap(),
      where: 'ID = ?',
      whereArgs: [module.id], // 使用模块的ID作为更新条件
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
    DatabaseHelper dbHelper = DatabaseHelper();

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