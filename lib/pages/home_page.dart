import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../api/common.api.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // appBar: AppBar(title: const Text('主页'), backgroundColor: Colors.red),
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
                context.push('/settings'); //跳到下一页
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
