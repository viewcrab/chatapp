// pages/login/login_controller.dart
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/material.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/global/global.dart';

class LoginController extends GetxController {
  // ========== 表单相关 ==========
  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  // ========== 响应式状态 ==========
  var rememberMe = false.obs;
  var isPasswordVisible = false.obs;
  var isLoading = false.obs;

  // ========== 存储 ==========
  final box = GetStorage();

  // ========== 生命周期 ==========
  @override
  void onInit() {
    super.onInit();
    _loadSavedLoginInfo();
  }

  @override
  void onClose() {
    usernameController.dispose();
    passwordController.dispose();
    super.onClose();
  }

  // ========== 存储相关 ==========

  /// 加载保存的登录信息
  void _loadSavedLoginInfo() {
    usernameController.text = box.read('username') ?? '';
    final remember = box.read('rememberMe') ?? false;

    if (remember) {
      passwordController.text = box.read('password') ?? '';
    }
    rememberMe.value = remember;
  }

  /// 保存登录信息
  void _saveLoginInfo() {
    if (rememberMe.value) {
      box.write('username', usernameController.text);
      box.write('password', passwordController.text);
      box.write('rememberMe', true);
    } else {
      box.remove('password');
      box.write('rememberMe', false);
    }
  }

  /// 清除保存的账号
  void clearSavedAccount() {
    box.remove('username');
    box.remove('password');
    box.remove('rememberMe');

    usernameController.clear();
    passwordController.clear();
    rememberMe.value = false;

    Get.snackbar(
      '提示',
      '已清除保存的账号信息',
      backgroundColor: Colors.blue,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  // ========== UI 交互 ==========

  /// 切换密码可见性
  void togglePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }

  /// 切换记住密码
  void toggleRememberMe(bool? value) {
    if (value != null) {
      rememberMe.value = value;
    }
  }

  // ========== 业务逻辑 ==========

  /// 处理登录
  Future<void> handleLogin() async {
    // 表单验证
    if (!formKey.currentState!.validate()) {
      return;
    }

    isLoading.value = true;

    try {
      print('登录点击');
      final res = await CommonApi.loginUser(
        account: usernameController.text,
        secrectKey: passwordController.text,
      );

      if (res['code'] == 200) {
        // 保存登录信息
        _saveLoginInfo();

        print('token:${res['data']['accessToken']}');

        // 更新全局状态
        Global().updateToken(res['data']['token']);
        Global().updateUserCode(res['data']['userCode']);
        Global().updateUserName(res['data']['userName']);
        Global().updateUserId(res['data']['id'].toString());

        // 获取用户信息
        await _getUserMessage();
      } else {
        isLoading.value = false;
        Get.snackbar(
          '登录失败',
          res['message'] ?? '未知错误',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      isLoading.value = false;
      Get.snackbar(
        '错误',
        '网络请求失败: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /// 获取用户信息
  Future<void> _getUserMessage() async {
    try {
      final res = await CommonApi.getUserMessage(userCode: Global().userCode);

      if (res['code'] == '0') {
        Global().updateParkCode(res['data']['user']['industryParks']);
        Global().updateOrgId(res['data']['user']['invOrgId']);
        Global().updateOrgName(res['data']['user']['industryParks']);

        isLoading.value = false;
        // 跳转到首页，并清空路由栈
        Get.offAllNamed("/home");
      } else {
        isLoading.value = false;
        Get.snackbar(
          '获取用户信息失败',
          res['message'] ?? '未知错误',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      isLoading.value = false;
      Get.snackbar(
        '错误',
        '获取用户信息失败: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  // ========== 其他功能 ==========

  /// 忘记密码
  void forgotPassword() {
    Get.snackbar(
      '提示',
      '忘记密码功能暂未实现2',
      backgroundColor: Colors.orange,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// 注册
  void register() {
    Get.snackbar(
      '提示',
      '注册功能暂未实现',
      backgroundColor: Colors.orange,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
    );
  }
}
