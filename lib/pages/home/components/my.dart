import 'package:flutter/material.dart';
import 'package:itv/components/click_link.dart';
import 'package:itv/global/global.dart';
import 'package:get/get.dart'; // 引入 GetX
class My extends StatefulWidget {
  final bool version;
  const My({super.key, this.version = false});

  @override
  _MyState createState() => _MyState();
}

class _MyState extends State<My> with AutomaticKeepAliveClientMixin {
  @override
  void initState() {
    super.initState();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: Column(
        children: [
          // 顶部状态栏区域的颜色
          Container(
            color: Colors.blue, // 顶部状态栏背景色
            height: MediaQuery.of(context).padding.top,
          ),

          Container(
            color: Colors.white,
            child:  ClickLink(
              title: Global().userName,
              fontSize: 20,
              backgroundColor: Colors.white,
              padding: const  EdgeInsets.fromLTRB(16, 30, 16, 30),
              leftIcon: Image.asset(
                // 加载失败时显示本地图片
                'assets/touxiang@3x.png',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
              ),
              onTap: () {

                Get.toNamed('/scanner');
                // context.push('/user/info');
              },
            ),
          ),
          SizedBox(height: 10),
          Container(
            color: Colors.white,
            child: Column(
              children: [
                ClickLink(
                  title: 'userCode'.tr,
                  backgroundColor: Colors.white,
                  icon: 0xe605,
                  onTap: () {

                    Get.toNamed('/user/code');
                  },
                ),
                const Divider(
                  // 这里使用 Divider
                  height: 1, // 分隔线区域的高度
                  thickness: 1, // 分隔线的粗细
                  color: Color(0xFFEEEEEE), // 分隔线的颜色
                ),
                ClickLink(
                  title: '设置',
                  backgroundColor: Colors.white,
                  icon: 0xe74c,
                  onTap: () {
                    Get.toNamed('/user/setting');
                  },
                ),
                const Divider(
                  // 这里使用 Divider
                  height: 1, // 分隔线区域的高度
                  thickness: 1, // 分隔线的粗细
                  color: Color(0xFFEEEEEE), // 分隔线的颜色
                ),
                ClickLink(
                  title: '组织',
                  backgroundColor: Colors.white,
                  icon: 0xe7b5,
                  onTap: () {
                  },
                ),
              ],
            )
          )
        ],
      ),
    );
  }
}
