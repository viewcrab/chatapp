// home_page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'home_controller.dart';
import './components/tab.dart';
import './components/my_app_view.dart';  // 导入 MyAppView
import './components/my_view.dart';  
import './components/tab_message.dart';
import 'components/my_view.dart';

class HomePage extends GetView<HomeController> {
  const HomePage({super.key});
  
  @override
  Widget build(BuildContext context) {
    final HomeController controller = Get.put(HomeController());
    
    return Scaffold(
      backgroundColor: Colors.blue,
      body: Container(
        color: const Color(0xffeeeeee),
        child: Column(
          children: [
            Expanded(
              flex: 1,
              child: Obx(
                () => TabBarView(
                  controller: controller.tabController,
                  physics: controller.forbidLR.value
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  children: [
                    // Tab 1: 消息
                    TabMessage(
                      items: controller.messages.toList(),
                      version: controller.messageVersion.value,
                      refresh: controller.getMessage,
                    ),

                    // Tab 2: MyApp - 使用 ValueKey 方式
                    MyAppView(
                      key: ValueKey('myapp_${controller.appVersion.value}'),
                    ),

                    // Tab 3: My
                    MyView(),
                  ],
                ),
              ),
            ),

            // 底部Tab导航
            Obx(
              () => HomeTab(
                index: controller.activeTabIndex.value,
                tabs: controller.tabs.toList(),
                onTab: (val) {
                  controller.changeTab(val);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}