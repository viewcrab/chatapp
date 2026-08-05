// home_controller.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/global/global.dart';
import 'package:itv/global/page.dart';
import 'package:itv/pages/home/components/my_app_controller.dart';
import 'package:itv/service/web_socket_service.dart';

class HomeController extends GetxController
    with GetTickerProviderStateMixin, WidgetsBindingObserver {
  // 响应式状态
  var activeTabIndex = 0.obs;
  var refreshNum = 0.obs;
  var forbidLR = false.obs;
  var messageVersion = 0.obs;
  var appVersion = false.obs;

  // 非响应式状态
  late TabController tabController;
  double _previousPosition = 0.0;
  final WebSocketService webSocketService = Get.find<WebSocketService>();

  // Tab数据
  var tabs = <Map<String, dynamic>>[
    {'icon': 0xe98d, 'label': 'message', 'sum': 0},
    {'icon': 0xe6a3, 'label': 'contacts', 'sum': 0},
    {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
    {'icon': 0xe602, 'label': 'my', 'sum': 0},
  ].obs;

  var messages = <Map<String, dynamic>>[].obs;

  // 方式1: 如果使用 GetX 方式，不需要 GlobalKey
  // 移除这行
  // final GlobalKey<MyAppState> childKey = GlobalKey<MyAppState>();

  // 方式2: 如果必须使用 GlobalKey（使用 StatefulWidget 版本）
  // 需要创建对应的 State 类，下面会提供

  @override
  void onInit() {
    super.onInit();
    // 注册 App 生命周期监听：退出/后台时发离线通知
    WidgetsBinding.instance.addObserver(this);
    // 初始化TabController
    tabController = TabController(length: 4, vsync: this);

    tabController.addListener(_handleTabChange);
    tabController.animation?.addListener(_tabAnimation);

    // 监听消息
    webSocketService.onMessage((data) {
      // 处理消息
    });

    // 监听在线用户
    ever(webSocketService.onLineUserList, (List<UserDetailItem> users) {
      // 更新UI
    });

    // 监听连接状态
    ever(webSocketService.isConnected, (bool connected) {
      // 处理连接状态变化
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // App 进入后台或退出：发离线通知 + 断开 WebSocket
    // 后端 handleDisconnect 会自动移除 onlineUsers 并广播给其他用户
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      webSocketService.clearUserInfo();
      webSocketService.close();
    } else if (state == AppLifecycleState.resumed) {
      // App 恢复前台：重连 WebSocket（connect 内部会重新发 USER_INFO）
      webSocketService.connect();
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    // 控制器销毁时发离线通知 + 断开 WebSocket
    webSocketService.clearUserInfo();
    webSocketService.close();
    tabController.removeListener(_handleTabChange);
    tabController.dispose();
    super.onClose();
  }

  void _handleTabChange() {
    activeTabIndex.value = tabController.index;
  }

  void _tabAnimation() {
    final double currentPosition = tabController.animation!.value;
    final bool isSwipingRight = currentPosition > _previousPosition;

    // 预测目标 Tab
    int targetIndex;
    if (isSwipingRight) {
      targetIndex = currentPosition.ceil();
    } else {
      targetIndex = currentPosition.floor();
    }
    _previousPosition = currentPosition;
  }

  // 切换Tab
  void changeTab(int index) {
    activeTabIndex.value = index;
    tabController.animateTo(index);
  }

  // 获取消息
  Future<void> getMessage() async {
    try {
      final res = await CommonApi.getMessage(
        industryParkCode: Global().parkCode,
      );
      final items = res['data'].cast<Map<String, dynamic>>();
      List<Map<String, dynamic>> newMessages = [];
      int num = 0;

      for (var item in items) {
        num += item['orderNum'] as int;
        if (item['orderNum'] <= 0) continue;

        switch (item['orderType']) {
          case 1:
            newMessages.add({
              'label': '到货接收',
              'sum': item['orderNum'],
              'icon': 'assets/index_zujiechaxun.png',
              'type': 1,
            });
            break;
          case 2:
            newMessages.add({
              'label': '退货接收',
              'sum': item['orderNum'],
              'icon': 'assets/index_guihuanchaxun.png',
              'type': 2,
            });
            break;
          case 3:
            newMessages.add({
              'label': '拣货出库',
              'sum': item['orderNum'],
              'icon': 'assets/index_pandianchaxun.png',
              'type': 3,
            });
            break;
          case 4:
            newMessages.add({
              'label': 'checkTitle',
              'sum': item['orderNum'],
              'icon': 'assets/index_huishouchaxun.png',
              'type': 4,
            });
            break;
        }
      }

      // 更新数据
      tabs.value = [
        {'icon': 0xe98d, 'label': 'message', 'sum': num},
        {'icon': 0xe6a3, 'label': 'contacts', 'sum': 0},
        {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
        {'icon': 0xe602, 'label': 'my', 'sum': 0},
      ];
      messages.value = newMessages;
    } catch (e) {
      // 错误处理
      Get.snackbar('错误', '获取消息失败');
    }
  }

  // 刷新MyApp数据 - 使用 GetX 方式
  void refreshMyApp() {
    try {
      // 通过 Get.find 获取 MyAppController 并刷新
      final myAppController = Get.find<MyAppController>();
      myAppController.refreshData();
    } catch (e) {
      print('刷新MyApp失败: $e');
    }
  }

  // 更新AppVersion - 触发 MyAppView 重建
  void updateAppVersion() {
    appVersion.toggle();
  }

  // 路由返回后刷新
  void onPageReturn() {
    // 可以在这里刷新
  }
}