import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../api/common.api.dart';
import '../style/text_style.dart';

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
            Container(
              height: 44,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  InkWell(
                      onTap: () {
                        setState(() {
                          activeTabIndex = 0;
                        });
                        // 添加你的点击处理逻辑
                      },
                      child: AnimatedDefaultTextStyle(
                          duration: Duration(milliseconds: 100),
                          style: activeTabIndex == 0
                              ? FontStyle.tabActive
                              : FontStyle.tabGrey,
                          child: const Text('歌曲'))),
                  const Text(' | ',
                      style: TextStyle(fontSize: 14, color: Colors.white)),
                  InkWell(
                      onTap: () {
                        setState(() {
                          activeTabIndex = 1;
                        });
                        print('Text被点击了');
                        // 添加你的点击处理逻辑
                      },
                      child: AnimatedDefaultTextStyle(
                          duration: Duration(milliseconds: 100),
                          style: activeTabIndex == 1
                              ? FontStyle.tabActive
                              : FontStyle.tabGrey,
                          child: Text('歌词'))),
                ],
              ),
            ),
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
