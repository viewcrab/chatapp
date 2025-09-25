import 'package:flutter/material.dart';
import 'package:itv/components/click_link.dart';
import 'package:itv/global/global.dart';
import 'package:itv/components/elButton/el_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:itv/lang/lang.dart';

class UserSetting extends StatelessWidget {
  const UserSetting({super.key});

  Future<void> changeToUser(BuildContext context) async {
    final res = await showCupertinoModalPopup<String>(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('语言选择'), // 操作表标题
        actions: <Widget>[
          // 普通操作选项
          CupertinoActionSheetAction(
            child: const Text('中文', style: TextStyle(color: Color(0xFF333333), fontWeight: FontWeight.normal)),
            onPressed: () {
              Navigator.pop(context, 'zh'); // 关闭弹窗并返回'share'
            },
          ),
          // 默认操作（文字加粗）
          CupertinoActionSheetAction(
            child: const Text('英文', style: TextStyle(color: Color(0xFF333333),fontWeight: FontWeight.normal)),
            onPressed: () {
              Navigator.pop(context, 'en');
            },
            isDefaultAction: true, // 设置为默认操作选项
          ),
          // 破坏性操作（文字显示为红色）
          CupertinoActionSheetAction(
            child: const Text('日文', style: TextStyle(color: Color(0xFF333333), fontWeight: FontWeight.normal)),
            onPressed: () {
              Navigator.pop(context, 'jap');
            },
            isDestructiveAction: true, // 设置为破坏性操作选项
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          child: const Text('取消'),
          onPressed: () {
            Navigator.pop(context, 'cancel'); // 关闭弹窗并返回'cancel'
          },
        ),
      ),
    );
    if (res == 'ok') {}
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
            title: '语言',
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
