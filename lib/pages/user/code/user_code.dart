import 'package:flutter/material.dart';
import 'package:itv/components/click_link.dart';
import 'package:itv/global/global.dart';
import 'package:itv/components/elButton/el_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
class UserCode extends StatelessWidget {
  const UserCode({super.key});

  Future<void> changeToUser(BuildContext context) async {
   final res = await showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text('操作确认'),
          content: Text('是否确认切换用户'),
          actions: <Widget>[
            CupertinoDialogAction(
              child: Text('取消', style: TextStyle(color: Colors.grey)),
              isDefaultAction: true, // 通常用于表示默认或安全操作
              onPressed: () {
                Navigator.of(context).pop('cancel'); // 关闭弹框并返回结果
              },
            ),
            CupertinoDialogAction(
              child: Text('确认', style: TextStyle(color: Colors.blue)), // 重要操作常标红
              isDestructiveAction: true, // 表示这是一个具有破坏性的操作
              onPressed: () {
                Navigator.of(context).pop('ok'); // 关闭弹框并返回结果
              },
            ),
          ],
        );
      },
    );
    if (res == 'ok') {
      _clearSavedAccount(context);
    }

  }


  Future<void> _clearSavedAccount(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('password');
    await prefs.remove('rememberMe');
    Global().updateParkCode('');
    Global().updateParkList([]);
    Global().updateOrgId('');
    context.go('/login');

  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '帐户',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Column(
        children: [
          ClickLink(
            title: '切换用户',
            fontSize: 16,
            backgroundColor: Colors.white,
            padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
            leftIcon: Text(''),
            onTap: () {
              changeToUser(context);
            },
          ),
          Expanded(child: Container()),
          FractionallySizedBox(
            widthFactor: 0.8, // 80% 的父容器宽度
            child: ElButton(
              text: '退出登录',
              backgroundColor: Colors.red,
              onPressed: () {
                _clearSavedAccount(context);
              },
            ),
          ),
          SizedBox(height: 80),
        ],
      ),
    );
  }
}
