import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tdesign_flutter/tdesign_flutter.dart';
import '../../sql/sql.dart';
import 'package:sqflite/sqflite.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
// import 'package:getwidget/getwidget.dart';

class SqlPage extends StatefulWidget {
  const SqlPage({super.key});
  @override
  SqlState createState() => SqlState();
}

class SqlState extends State<SqlPage> {
  late Database db;
  @override
  void initState() {
    super.initState();
    initDatabase();
  }

  Future<void> initDatabase() async {
    try {
      db = await openCrossPlatformDatabase();
      print('数据库已成功打开: ${db.path}');
    } catch (e) {
      print('打开数据库失败: $e');
    }
  }

  Future<void> createUserTable() async {
    await db.execute('''
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      userCode TEXT UNIQUE NOT NULL,
      pwd TEXT NOT NULL,
      phone TEXT,
      name TEXT
    )
  ''');
  }

// 插入管理员账号
  Future<void> insertAdminUser() async {
    try {
      await db.insert(
          'users',
          {
            'userCode': 'admin',
            'pwd': 'admin888', // 注意：实际应用中应该存储加密后的密码
            'phone': '',
            'name': '系统管理员'
          },
          conflictAlgorithm: ConflictAlgorithm.ignore // 如果已存在则忽略
          );
      print('管理员账号已创建');
    } catch (e) {
      print('创建管理员账号失败: $e');
    }
  }

  String _hashPassword(String plainPassword) {
    final bytes = utf8.encode(plainPassword);
    final hash = sha256.convert(bytes);
    return hash.toString();
  }

  Future<bool> validateUser(String userCode, String password) async {
    final results = await db.query('users',
        where: 'userCode = ?', whereArgs: [userCode], limit: 1);

    if (results.isEmpty) return false;

    print('-----------');
    print(results.toString());
    final user = results.first;
    final hashedInput = _hashPassword(password);
    return user['pwd'] == hashedInput;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SQL',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        leading: IconButton(icon: Icon(Icons.menu), onPressed: () {}),
        actions: [
          // IconButton(
          //     icon: Icon(Icons.search), color: Colors.white, onPressed: () {}),
          IconButton(
              icon: const Icon(Icons.share),
              color: Colors.white,
              onPressed: () {}),
          PopupMenuButton<String>(
            position: PopupMenuPosition.under,
            child: const IconButton(
              icon: Icon(Icons.menu),
              color: Colors.white,
              onPressed: null, // 必须设为null，由PopupMenuButton接管点击
            ),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'settings',
                child: Text('设置'),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('退出登录'),
              ),
            ],
          )
        ],
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('这是应用的主页面'),
            ElevatedButton(
              onPressed: () async {
                createUserTable();
              },
              child: const Text(
                '创建用户表',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                validateUser('admin', 'admin888');
              },
              child: const Text('插入用户'),
            ),
          ],
        ),
      ),
    );
  }
}
