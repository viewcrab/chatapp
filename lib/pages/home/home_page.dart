import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:fluterapp/api/common.api.dart';
import 'package:fluterapp/style/text_style.dart';
import './components/tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  _HomePage createState() => _HomePage();
}

class _HomePage extends State<HomePage> {
  int activeTabIndex = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue,
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
              image: AssetImage('../assets/bg.jpg'), // 本地图片
              fit: BoxFit.cover, // 覆盖整个区域
              opacity: 0.5),
        ),
        child: Column(
          children: [
            HomeTab(
                index: activeTabIndex,
                tabs: const ['歌曲', '歌词'],
                onTab: (val) {
                  Timer(Duration(seconds: 3), () {
                    print('===3=====2222===33');
                    setState(() {
                      activeTabIndex = 0;
                    });
                    print(activeTabIndex);
                  });
                }),
            Expanded(
              flex: 2, // 占 2 份空间
              child: Container(),
            ),
          ],
        ), // 你的页面内容
      ),
    );
  }
}
