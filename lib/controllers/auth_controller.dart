import 'package:get/get.dart';
import '../models/user_info.dart';

class AuthController extends GetxController {
  // 可观察状态
  var isLoggedIn = false.obs;
  var userInfo = Rx<UserInfo?>(null);
  var isLoading = false.obs;
  var errorMessage = ''.obs;

  // 计算属性
  String get userName => userInfo.value?.name ?? '游客';
  String? get userAvatar => userInfo.value?.avatar;
  String? get userToken => userInfo.value?.token;

  /// 登录
  Future<bool> login(String username, String password) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      // 模拟网络请求
      await Future.delayed(const Duration(seconds: 1));
      
      // 模拟登录成功
      final user = UserInfo(
        id: '123456',
        name: username,
        email: '$username@example.com',
        token: 'fake_token_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      userInfo.value = user;
      isLoggedIn.value = true;
      isLoading.value = false;
      
      return true;
    } catch (e) {
      isLoading.value = false;
      errorMessage.value = '登录失败: ${e.toString()}';
      return false;
    }
  }

  /// 登出
  Future<void> logout() async {
    userInfo.value = null;
    isLoggedIn.value = false;
    // 跳转到登录页
    Get.offAllNamed('/login');
  }

  /// 检查登录状态
  Future<void> checkLoginStatus() async {
    // 从本地存储读取 token 并自动登录
    // 这里可以集成 SharedPreferences 或 Hive
  }

  @override
  void onInit() {
    super.onInit();
    checkLoginStatus();
  }

  @override
  void onClose() {
    // 清理资源
    super.onClose();
  }
}