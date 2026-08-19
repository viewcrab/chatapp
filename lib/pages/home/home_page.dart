import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'home_controller.dart';
import './components/tab.dart';
import './components/my_app_view.dart';
import './components/my_view.dart';
import './components/tab_message.dart';
import './components/tab_contacts.dart';
import './components/mini_program_pull_down.dart';
import 'package:itv/components/network_banner.dart';

class HomePage extends GetView<HomeController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final HomeController controller = Get.put(HomeController());

    return Scaffold(
      backgroundColor: Colors.blue,
      body: Column(
        children: [
          // ==== 网络状态横幅（在顶部） ====
          const NetworkBanner(),
          
          // 原有的 MiniProgramPullDown
          Expanded(
            child: MiniProgramPullDown(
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
                            const TabMessage(),
                            const TabContacts(),
                            MyAppView(
                              key: ValueKey('myapp_${controller.appVersion.value}'),
                            ),
                            MyView(),
                          ],
                        ),
                      ),
                    ),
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
          ),
        ],
      ),
    );
  }
}