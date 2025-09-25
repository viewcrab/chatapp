import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/components/cell_bar.dart';
import 'package:itv/global/global.dart';

class UserInfo extends StatelessWidget {
  const UserInfo({super.key});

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
          CellBar(
            title: Global().userName,
            fontSize: 20,
            backgroundColor: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
            leftIcon: Image.asset(
              // 加载失败时显示本地图片
              'assets/touxiang@3x.png',
              width: 60,
              height: 60,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(height: 10,),
          CellBar(
            title: Global().userCode,
            fontSize: 16,
            backgroundColor: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            leftIcon: Text('帐号:'),
          ),

          const Divider(
            // 这里使用 Divider
            height: 1, // 分隔线区域的高度
            thickness: 1, // 分隔线的粗细
            color: Color(0xFFEEEEEE), // 分隔线的颜色
          ),
          CellBar(
            title: '*',
            fontSize: 16,
            backgroundColor: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            leftIcon: Text('移动电话:'),
          ),
          const Divider(
            // 这里使用 Divider
            height: 1, // 分隔线区域的高度
            thickness: 1, // 分隔线的粗细
            color: Color(0xFFEEEEEE), // 分隔线的颜色
          ),
          CellBar(
            title: '*',
            fontSize: 16,
            backgroundColor: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            leftIcon: Text('电子邮箱:'),
          )
        ],
      ),
    );
  }
}
