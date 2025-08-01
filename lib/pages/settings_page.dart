import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置页')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('这是应用的设置页面'),
            ElevatedButton(
              onPressed: () {
                context.pop();
              },
              child: const Text('返回主页'),
            ),
          ],
        ),
      ),
    );
  }
}
