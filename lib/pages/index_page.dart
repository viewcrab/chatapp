import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../api/common.api.dart';
import 'package:tdesign_flutter/tdesign_flutter.dart';
// import 'package:getwidget/getwidget.dart';

class IndexPage extends StatelessWidget {
  const IndexPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('自定义标题',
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
                // var res = await createUser(email: 'sss@qq.com', name: 'user');
                // print('结果');
                // print(res.toString());
                // if (res['status'] == 404) {
                //   print('----------失败');
                // }
                context.push('/wechat'); //跳到下一页
                // Navigator.pushNamed(context, '/settings',
                //     arguments: {'userId': 12});
              },
              child: const Text(
                '前往设置页',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pushNamed(context, '/profile');
              },
              child: const Text('前往个人资料页'),
            ),
          ],
        ),
      ),
    );
  }
}
