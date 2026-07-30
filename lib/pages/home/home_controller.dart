// home_controller.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/global/global.dart';
import 'package:itv/global/page.dart';
import 'package:itv/pages/home/components/my_app.dart';

class HomeController extends GetxController with GetTickerProviderStateMixin {
  // 响应式状态
  var activeTabIndex = 0.obs;
  var refreshNum = 0.obs;
  var forbidLR = false.obs;
  var messageVersion = 0.obs;
  var appVersion = false.obs;

  // 非响应式状态
  late TabController tabController;
  double _previousPosition = 0.0;

  // Tab数据
  var tabs = <Map<String, dynamic>>[
    {'icon': 0xe98d, 'label': 'message', 'sum': 0},
    {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
    {'icon': 0xe602, 'label': 'my', 'sum': 0},
  ].obs;

  var messages = <Map<String, dynamic>>[].obs;

  // GlobalKey 仍然可用
  final GlobalKey<MyAppState> childKey = GlobalKey<MyAppState>();

  @override
  void onInit() {
    super.onInit();
    // 初始化TabController
    tabController = TabController(length: 3, vsync: this);

    tabController.addListener(_handleTabChange);
    tabController.animation?.addListener(_tabAnimation);

    // 加载消息
    getMessage();
  }

  @override
  void onClose() {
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
        {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
        {'icon': 0xe602, 'label': 'my', 'sum': 0},
      ];
      messages.value = newMessages;
    } catch (e) {
      // 错误处理
      Get.snackbar('错误', '获取消息失败');
    }
  }

  // 刷新MyApp数据
  void refreshMyApp() {
    childKey.currentState?.restartData();
  }

  // 更新App版本（触发子组件刷新）
  void updateAppVersion() {
    appVersion.toggle();
  }

  // 路由返回后刷新
  void onPageReturn() {
    // final previousRoute = Get.routing.previous;
    // final currentRoute = Get.routing.current;

    // if (PageRestart().myApp) {
    //   refreshMyApp();
    //   PageRestart().updateMyApp(false);
    // }
  }
}
