import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:fluterapp/api/common.api.dart';
import 'package:fluterapp/style/text_style.dart';
import './components/tab.dart';
import './components/tab_one.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  _HomePage createState() => _HomePage();
}

class _HomePage extends State<HomePage> with SingleTickerProviderStateMixin {
  int activeTabIndex = 0;
  bool forbidLR = false;
  late TabController _tabController;
  double _previousPosition = 0.0;
  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2, // 标签数量
      vsync: this, // 提供动画帧回调
    );
    _tabController.addListener(_handleTabChange);

    _tabController.animation?.addListener(_tabAnimation);
  }

  void _handleTabChange() {
    setState(() {
      activeTabIndex = _tabController.index;
    });
  }

  void _tabAnimation() {
    final double currentPosition = _tabController.animation!.value;
    final bool isSwipingRight = currentPosition > _previousPosition;

    // 预测目标 Tab
    int targetIndex;
    if (isSwipingRight) {
      targetIndex = currentPosition.ceil(); // 向右滑取上限（如 0.3 → 1）
    } else {
      targetIndex = currentPosition.floor(); // 向左滑取下限（如 1.7 → 1）
    }

    print("预测目标 Tab: $targetIndex");
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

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
                  setState(() {
                    activeTabIndex = val;
                    _tabController.animateTo(val);
                  });
                }),
            Expanded(
              flex: 1, // 占 2 份空间
              child: TabBarView(
                controller: _tabController,
                physics: forbidLR ? const NeverScrollableScrollPhysics() : null,
                children: [
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        Container(height: 500, color: Colors.red),
                        Container(height: 500, color: Colors.green),
                        Container(height: 500, color: Colors.blue),
                      ],
                    ),
                  ),
                  TabOne()
                ],
              ),
            ),
          ],
        ), // 你的页面内容
      ),
    );
  }
}
