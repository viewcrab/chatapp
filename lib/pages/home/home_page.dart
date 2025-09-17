
import 'package:flutter/material.dart';
import './components/tab.dart';
import './components/tab_one.dart';
import './components/tab_message.dart';
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  _HomePage createState() => _HomePage();
}

class _HomePage extends State<HomePage> with SingleTickerProviderStateMixin {
  int activeTabIndex = 0;
  bool forbidLR = false;
  late BuildContext self;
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
      appBar: AppBar(
        title: const Text('消息',
            style: TextStyle(color: Colors.white, fontSize: 16)),

        actions: [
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
      body: Container(
        color: Color(0xffeeeeee),
        child: Column(
          children: [

            Expanded(
              flex: 1, // 占 2 份空间
              child: TabBarView(
                controller: _tabController,
                physics: forbidLR ? const NeverScrollableScrollPhysics() : null,
                children: [
                  TabMessage(),
                  TabOne()
                ],
              ),
            ),

             HomeTab(
                index: activeTabIndex,
                tabs: const ['消息', '应用', '我的'],
                onTab: (val) {
                  setState(() {
                    activeTabIndex = val;
                    _tabController.animateTo(val);
                  });}),
          ],
        ), // 你的页面内容
      ),
    );
  }
}
