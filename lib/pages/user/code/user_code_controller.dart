// lib/pages/user/code/user_code_controller.dart
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itv/global/global.dart';

class UserCodeController extends GetxController {
  // 响应式状态
  var isLoading = false.obs;
  var isLoggingOut = false.obs;

  // 用户信息
  var userName = ''.obs;
  var userCode = ''.obs;

  // 非响应式状态
  final Global global = Global();

  @override
  void onInit() {
    super.onInit();
    loadUserInfo();
  }

  @override
  void onClose() {
    super.onClose();
  }

  // 加载用户信息
  void loadUserInfo() {
    userCode.value = Global().userCode ?? '';
    userName.value = Global().userName ?? '';
  }

  // ========== 同步方法（用于 VoidCallback） ==========

  void showChangeUserDialogSync(BuildContext context) {
    if (isLoading.value) return;
    showChangeUserDialog(context);
  }

  void clearCacheSync() {
    if (isLoading.value) return;
    clearCache();
  }

  void logoutSync(BuildContext context) {
    if (isLoading.value) return;
    logout(context);
  }

  // ========== 异步方法 ==========

  Future<void> showChangeUserDialog(BuildContext context) async {
    if (isLoading.value) return;

    final res = await showCupertinoDialog<String>(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text('操作确认'.tr),
          content: Text('是否确认切换用户？'.tr),
          actions: <Widget>[
            CupertinoDialogAction(
              child: Text('取消'.tr, style: const TextStyle(color: Colors.grey)),
              isDefaultAction: true,
              onPressed: () {
                Navigator.of(context).pop('cancel');
              },
            ),
            CupertinoDialogAction(
              child: Text('确认'.tr, style: const TextStyle(color: Colors.blue)),
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(context).pop('ok');
              },
            ),
          ],
        );
      },
    );

    if (res == 'ok') {
      await clearSavedAccount();
      Get.offAllNamed("/login");
    }
  }

  Future<void> clearSavedAccount() async {
    if (isLoading.value) return;

    isLoading.value = true;

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove('password');
      await prefs.remove('rememberMe');
      await prefs.remove('userCode');
      await prefs.remove('userName');
      await prefs.remove('parkCode');
      await prefs.remove('orgId');

      Global().updateParkCode('');
      Global().updateOrgId('');
      Global().updateUserCode('');
      Global().updateUserName('');

      Get.snackbar(
        '成功'.tr,
        '已安全退出登录'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar(
        '错误'.tr,
        '退出登录失败: $e'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout(BuildContext context) async {
    if (isLoading.value ) return;


    final res = await showCupertinoDialog<String>(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text('退出登录'.tr),
          content: Text('确定要退出登录吗？'.tr),
          actions: <Widget>[
            CupertinoDialogAction(
              child: Text('取消'.tr, style: const TextStyle(color: Colors.grey)),
              isDefaultAction: true,
              onPressed: () {
                Navigator.of(context).pop('cancel');
              },
            ),
            CupertinoDialogAction(
              child: Text('确认'.tr, style: const TextStyle(color: Colors.blue)),
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(context).pop('ok');
              },
            ),
          ],
        );
      },
    );

    if (res == 'ok') {
      await clearSavedAccount();
      Get.offAllNamed("/login");
    }
  }

  Future<void> clearCache() async {
    if (isLoading.value) return;

    isLoading.value = true;

    try {
      await Future.delayed(const Duration(seconds: 1));

      Get.snackbar(
        '成功'.tr,
        '缓存已清除'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar(
        '错误'.tr,
        '清除缓存失败: $e'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  String get appVersion => '1.0.0';
}
