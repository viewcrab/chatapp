// home_page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'home_controller.dart';
import './components/tab.dart';
import './components/my_app_view.dart';  // 导入 MyAppView
import './components/my_view.dart';
import './components/tab_message.dart';
import './components/tab_contacts.dart';
import './components/mini_program_pull_down.dart';

class HomePage extends GetView<HomeController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final HomeController controller = Get.put(HomeController());

    return Scaffold(
      backgroundColor: Colors.blue,
      // MiniProgramPullDown 提升到 HomePage 层级，包裹整个内容区
      // （含 TabBarView + 底部 tab），下拉时底部 tab 随整体下移隐藏
      body: MiniProgramPullDown(
        child: Container(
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
                      // Tab 1: 消息 - 最近对话人列表
                      const TabMessage(),

                      // Tab 2: 通讯录 - 全量用户分页 + 搜索
                      const TabContacts(),

                      // Tab 3: MyApp - 使用 ValueKey 方式
                      MyAppView(
                        key: ValueKey('myapp_${controller.appVersion.value}'),
                      ),

                      // Tab 4: My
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
      ),
    );
  }
}