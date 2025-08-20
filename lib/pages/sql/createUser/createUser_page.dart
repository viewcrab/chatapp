import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tdesign_flutter/tdesign_flutter.dart';
import 'package:itv/sql/sql.dart';
import 'package:sqflite/sqflite.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
// import './createUser_config.dart';
// import 'package:getwidget/getwidget.dart';

class CreateUserPage extends StatefulWidget {
  const CreateUserPage({super.key});
  @override
  CreateUserState createState() => CreateUserState();
}

class CreateUserState extends State<CreateUserPage> {
  late Database db;

  List<TextEditingController> _controller = [];

  Map<String, dynamic> params = {'userCode': '12', 'name': '21', 'pwd': '12', 'phone': '12'};

  @override
  void initState() {
    super.initState();
    initDatabase();
    print(params.toString());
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
    final results = await db.query('users', where: 'userCode = ?', whereArgs: [userCode], limit: 1);

    if (results.isEmpty) return false;

    final user = results.first;
    final hashedInput = _hashPassword(password);
    return user['pwd'] == hashedInput;
  }

  final Map<String, TDFormValidation> formRules = {
    'userCode': TDFormValidation(
      validate: (value) => value == null || value.isEmpty ? 'empty' : null,
      errorMessage: '输入不能为空',
      type: TDFormItemType.input,
    ),
  };

  Future<void> onSubmit(Map<String, dynamic> formData, isValidateSuc) async {}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('创建用户')),
      body: TDForm(
        data: params,
        rules: formRules,
        isHorizontal: true,
        onSubmit: onSubmit,
        btnGroup: const [
          // TDButton(
          //   text: '提交',
          //   size: TDButtonSize.large,
          //   type: TDButtonType.fill,
          // )
        ],
        items: [
          TDFormItem(
            label: '用户名',
            name: 'userCode',
            labelWidth: 60,
            type: TDFormItemType.input,
            child: TDInput(
              inputDecoration: const InputDecoration(
                hintText: "请输入用户名",
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(0),
                hintStyle: TextStyle(color: Colors.blueGrey),
              ),
              onChanged: (val) {
                print(params.toString());
              },
            ),
          ),
          TDFormItem(
            label: '用户名',
            name: 'userCode',
            labelWidth: 60,
            type: TDFormItemType.input,
            child: TDInput(),
          ),
          TDFormItem(
            label: '用户名',
            labelWidth: 60,
            type: TDFormItemType.input,
            child: TDInput(),
          )
        ],
      ),
    );
  }
}
