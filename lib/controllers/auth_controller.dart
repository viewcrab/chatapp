// lib/controllers/user_controller.dart
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:itv/models/user_model.dart';

class AuthController extends GetxController {
  // 使用 Rx 变量实现响应式
  final user = Rx<UserModel?>(null);

  // GetStorage 实例
  final box = GetStorage();

  // 存储键名
  static const String USER_KEY = 'user_data';

  @override
  void onInit() {
    super.onInit();
    // 初始化时从本地加载数据
    loadUserFromStorage();
  }

  // 从本地存储加载用户数据
  void loadUserFromStorage() {
    final userData = box.read(USER_KEY);
    if (userData != null) {
      user.value = UserModel.fromJson(userData);
    }
  }

  // 保存用户数据（登录时调用）
  void saveUser(UserModel userData) {
    user.value = userData;
    // 保存到本地存储
    box.write(USER_KEY, userData.toJson());
  }

  // 更新用户信息（部分更新）
  void updateUser({
    String? refreshToken,
    String? token,
    String? userCode,
    String? mobile,
    String? nickName,
    String? name,
    String? avatar,
    String? id,
  }) {
    if (user.value != null) {
      user.value = user.value!.copyWith(
        refreshToken: refreshToken,
        token: token,
        userCode: userCode,
        mobile: mobile,
        nickName: nickName,
        name: name,
        avatar: avatar,
        id: id,
      );
      // 更新存储
      box.write(USER_KEY, user.value!.toJson());
    }
  }

  // 更新 Token
  void updateToken(String newToken, String newRefreshToken) {
    if (user.value != null) {
      user.value = user.value!.copyWith(
        token: newToken,
        refreshToken: newRefreshToken,
      );
      box.write(USER_KEY, user.value!.toJson());
    }
  }

  // 清除用户数据（退出登录）
  void clearUser() {
    user.value = null;
    box.remove(USER_KEY);
  }

  // 检查是否已登录
  bool get isLoggedIn => user.value != null && user.value!.token != null;

  // 获取 Token
  String? get token => user.value?.token;

  // 获取 RefreshToken
  String? get refreshToken => user.value?.refreshToken;

  // 获取用户信息
  UserModel? get userInfo => user.value;

  // 获取用户名
  String? get nickName => user.value?.nickName;

  String? get name => user.value?.name;

  String? get avatar => user.value?.avatar;

  String? get id => user.value?.id;
}
