// lib/pages/user/code/user_code.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/components/click_link.dart';
import 'package:itv/components/elButton/el_button.dart';
import 'package:itv/pages/user/code/user_code_controller.dart';

class UserCode extends GetView<UserCodeController> {
  const UserCode({super.key});

  @override
  Widget build(BuildContext context) {
    final UserCodeController controller = Get.put(UserCodeController());

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '帐户'.tr,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: GetBuilder<UserCodeController>(
        builder: (controller) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  _buildUserInfoCard(controller),
                  const Divider(height: 1, thickness: 1),

                  // ========== 切换用户 ==========
                  // ✅ 不使用 null，使用空函数或条件判断
                  ClickLink(
                    title: '切换用户'.tr,
                    fontSize: 16,
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
                    leftIcon: const Icon(Icons.swap_horiz, color: Colors.blue),
                    onTap: controller.isLoading.value
                        ? () {}  // ✅ 空函数代替 null
                        : () => controller.showChangeUserDialogSync(context),
                  ),

                  const Divider(height: 1, thickness: 1),

                  // ========== 清除缓存 ==========
                  ClickLink(
                    title: '清除缓存'.tr,
                    fontSize: 16,
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
                    leftIcon: const Icon(
                      Icons.cleaning_services,
                      color: Colors.orange,
                    ),
                    onTap: controller.isLoading.value
                        ? () {}  // ✅ 空函数代替 null
                        : controller.clearCacheSync,
                  ),

                  const Divider(height: 1, thickness: 1),

                  // 版本信息
                  Container(
                    padding: const EdgeInsets.all(16),
                    alignment: Alignment.center,
                    child: Text(
                      '版本: ${controller.appVersion}'.tr,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),

                  const Expanded(child: SizedBox()),

                  // ========== 退出登录按钮 ==========
                  FractionallySizedBox(
                    widthFactor: 0.8,
                    child: ElButton(
                      text: controller.isLoggingOut.value
                          ? '退出中...'.tr
                          : '退出登录'.tr,
                      backgroundColor: Colors.red,
                      onPressed: (controller.isLoading.value ||
                              controller.isLoggingOut.value)
                          ? () {}  // ✅ 空函数代替 null
                          : () => controller.logoutSync(context),
                    ),
                  ),
                  const SizedBox(height: 80),
                ],
              ),

              // 加载遮罩
              if (controller.isLoading.value || controller.isLoggingOut.value)
                Container(
                  color: Colors.black.withOpacity(0.3),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          controller.isLoggingOut.value
                              ? '正在退出...'.tr
                              : '处理中...'.tr,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUserInfoCard(UserCodeController controller) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Row(
        children: [
          const CircleAvatar(
            radius: 30,
            backgroundColor: Colors.blue,
            child: Icon(Icons.person, color: Colors.white, size: 35),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  controller.userName.value.isNotEmpty
                      ? controller.userName.value
                      : '用户'.tr,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  controller.userCode.value.isNotEmpty
                      ? '账号: ${controller.userCode.value}'.tr
                      : '',
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
          ),
          const Icon(Icons.check_circle, color: Colors.green),
        ],
      ),
    );
  }
}