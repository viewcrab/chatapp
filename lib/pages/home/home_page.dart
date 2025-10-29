import 'dart:async';

import 'package:flutter/material.dart';
import './components/tab.dart';
import './components/my_app.dart';
import './components/tab_message.dart';
import './components/my.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/global/global.dart';
import 'package:itv/routes/routes.dart';
import 'package:itv/global/page.dart';
import 'package:get/get.dart'; // 引入 GetX
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  _HomePage createState() => _HomePage();
}

class _HomePage extends State<HomePage> with SingleTickerProviderStateMixin, RouteAware, AutomaticKeepAliveClientMixin  {
  int activeTabIndex = 0;
  int refreshNum = 0;
  bool forbidLR = false;
  late BuildContext self;
  late TabController _tabController;
  double _previousPosition = 0.0;
  List<Map<String, dynamic>> tabs = [
    {'icon': 0xe98d, 'label': 'message', 'sum': 0},
    {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
    {'icon': 0xe602, 'label': 'my', 'sum': 0},
  ];
  List <Map<String, dynamic>> messages = [];
  @override
  bool get wantKeepAlive => true;
  late RouteObserver<ModalRoute<void>> _routeObserver;
  int messageVersion = 0;
  bool appVersion = false; // 用于通知道myapp tab刷新  子组监听该值的变去刷新

  final GlobalKey<MyAppState> _childKey = GlobalKey<MyAppState>(); // 这是最直接的方法，通过给子组件分配一个 GlobalKey，父组件可以直接访问子组件的 State 和方法。


  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3, // 标签数量
      vsync: this, // 提供动画帧回调
    );
    _tabController.addListener(_handleTabChange);
    _tabController.animation?.addListener(_tabAnimation);
    getMessage();
    // Timer(Duration(seconds: 3), () {
    //   Get.updateLocale(Locale('en'));
    //   // 在这里更新UI（需在 setState 或状态管理中）
    // });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 订阅路由观察者，监听当前页面的路由变化
    routeObserver.subscribe(this, ModalRoute.of(context)! as PageRoute);
  }
  @override
  void didPush() {
    super.didPush();
  }

  @override
  void didPop() {
    print('didPop');
    super.didPop();// 从其他页面返回时刷新数据
  }

  @override
  void didPopNext() {
    super.didPopNext();

    final previousRoute = Get.routing.previous; // 来源页面
    final currentRoute = Get.routing.current;   // 当前页面
    final closeRoute = routeObserver.getClosePage();
    if (PageRestart().myApp) {
      _childKey.currentState?.restartData();
      PageRestart().updateMyApp(false);
    }

    // print('---------------+==========');
    // print(routeObserver.getClosePage());
    // print(previousRoute);
    // print(currentRoute);

    // final routeStack = Navigator.of(context).widget.pages;
    // print(routeStack);
    // if (routeStack.isNotEmpty) {
    //   // 最后一个被弹出的路由就是来源路由
    //   final lastRoute = routeStack.last;
    //   print('------------------------');
    //   print(lastRoute);
    //   if (lastRoute.name == 'appshop') {
    //     setState(() {
    //       appVersion = !appVersion;
    //     });
    //   }
    // }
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
  }


  @override
  void dispose() {
    super.dispose();
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    routeObserver.unsubscribe(this);
  }


  Future<void> getMessage() async {
      final res = await CommonApi.getMessage(industryParkCode: Global().parkCode);
      final items = res['data'].cast<Map<String, dynamic>>();
      List <Map<String, dynamic>> newMessages = [];
      int num = 0;
      items.forEach((Map<String, dynamic> item) {
          num+= item['orderNum'] as int;
          if(item['orderNum'] <= 0) return;

          switch(item['orderType']) {
            case 1:
              newMessages.add({
                'label': '到货接收',
                'sum': item['orderNum'],
                'icon': 'assets/index_zujiechaxun.png',
                'type': 1
              });
              break;
            case 2:
              newMessages.add({
                'label': '退货接收',
                'sum': item['orderNum'],
                'icon': 'assets/index_guihuanchaxun.png',
                'type': 2
              });
              break;
            case 3:
              newMessages.add({
                'label': '拣货出库',
                'sum': item['orderNum'],
                'icon': 'assets/index_pandianchaxun.png',
                'type': 3
              });
              break;
            case 4:
              newMessages.add({
                'label': 'checkTitle',
                'sum': item['orderNum'],
                'icon': 'assets/index_huishouchaxun.png',
                'type': 4
              });
              break;
          }
      });

      setState(() {
        tabs = [
          {'icon': 0xe98d, 'label': 'message', 'sum': num},
          {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
          {'icon': 0xe602, 'label': 'my', 'sum': 0},
        ];
        messages = newMessages;
      });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: Colors.blue,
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
                  TabMessage(
                    items: messages,
                    version: messageVersion,
                    refresh: getMessage,
                ), MyApp(
                    key: _childKey,
                    version: appVersion,
                  ),
                My()
                ],
              ),
            ),

            HomeTab(
              index: activeTabIndex,
              tabs: tabs,
              onTab: (val) {
                setState(() {
                  activeTabIndex = val;
                  _tabController.animateTo(val);
                });
              },
            ),
          ],
        ), // 你的页面内容
      ),
    );
  }
}
