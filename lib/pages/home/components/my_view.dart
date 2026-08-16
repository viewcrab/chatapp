// pages/home/components/my_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/components/click_link.dart';
import 'package:itv/pages/home/components/my_controller.dart';

class MyView extends GetView<MyController> {
  final bool version;

  const MyView({super.key, this.version = false});

  @override
  Widget build(BuildContext context) {
    // 获取控制器
    final MyController controller = Get.put(MyController());

    return Scaffold(
      body: Column(
        children: [
          // 顶部状态栏区域的颜色
          Container(
            color: Colors.blue,
            height: MediaQuery.of(context).padding.top,
          ),

          // 用户信息卡片
          Obx(
            () => Container(
              color: Colors.white,
              child: ClickLink(
                title: controller.userName.value,
                fontSize: 20,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 30, 16, 30),
                leftIcon: Image.asset(
                  controller.userAvatar.value,
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                ),
                onTap: controller.goToUserInfo,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // 功能菜单
          Container(
            color: Colors.white,
            child: Column(
              children: [
                ClickLink(
                  title: 'user'.tr,
                  backgroundColor: Colors.white,
                  icon: 0xe605,
                  onTap: controller.goToUserCode,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEEEEE),
                ),
                ClickLink(
                  title: '扫码登录电脑',
                  backgroundColor: Colors.white,
                  leftIcon: const Icon(
                    Icons.qr_code_scanner,
                    size: 28,
                    color: Colors.grey,
                  ),
                  onTap: controller.goScanLogin,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEEEEE),
                ),
                ClickLink(
                  title: '设置'.tr,
                  backgroundColor: Colors.white,
                  icon: 0xe74c,
                  onTap: controller.goToSetting,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEEEEE),
                ),
                ClickLink(
                  title: '组织'.tr,
                  backgroundColor: Colors.white,
                  icon: 0xe7b5,
                  onTap: controller.goToOrganization,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
