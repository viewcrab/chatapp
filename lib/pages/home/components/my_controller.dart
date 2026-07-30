// controllers/my_controller.dart
import 'package:get/get.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/global/global.dart';

class MyController extends GetxController {
  // 响应式数据
  final authController = Get.find<AuthController>();
  var userName = ''.obs;
  var userAvatar = 'assets/touxiang@3x.png'.obs;

  @override
  void onInit() {
    super.onInit();
    // 初始化用户信息
    loadUserInfo();
  }
  
  // 加载用户信息
  void loadUserInfo() {
    userName.value = authController.nickName ?? authController.name ?? '未命名';
    // 如果有头像URL，可以在这里设置
    // userAvatar.value = Global().userAvatar ?? 'assets/touxiang@3x.png';
  }
  
  // 跳转到扫码
  void goToScanner() {
    Get.toNamed('/scanner');
  }
  
  // 跳转到用户信息
  void goToUserInfo() {
    Get.toNamed('/user/info');
  }
  
  // 跳转到用户码
  void goToUserCode() {
    Get.toNamed('/user/code');
  }
  
  // 跳转到设置
  void goToSetting() {
    Get.toNamed('/user/setting');
  }
  
  // 跳转到组织
  void goToOrganization() {
    // 实现组织跳转逻辑
    Get.snackbar('提示', '组织功能开发中');
  }
  
  // 退出登录
  void logout() {
    // 实现退出登录逻辑
    Get.defaultDialog(
      title: '提示',
      middleText: '确定要退出登录吗？',
      textConfirm: '确定',
      textCancel: '取消',
      onConfirm: () {
        // 清除用户信息
        Global().userName = '';
        // 跳转到登录页
        Get.offAllNamed('/login');
      },
    );
  }
}