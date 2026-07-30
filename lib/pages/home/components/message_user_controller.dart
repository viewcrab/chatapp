// message_user_controller.dart
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:itv/api/user.api.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/service/web_socket_service.dart';

/// 用户列表项（合并了在线状态）
class UserItem {
  final String id;
  final String userCode;
  final String name;
  final String? nickname;
  final String? mobile;
  final String? avatar;
  final bool isOnline;

  UserItem({
    required this.id,
    required this.userCode,
    required this.name,
    this.nickname,
    this.mobile,
    this.avatar,
    this.isOnline = false,
  });

  factory UserItem.fromJson(Map<String, dynamic> json) {
    return UserItem(
      id: json['id']?.toString() ?? '',
      userCode: json['userCode']?.toString() ?? '',
      name: json['name']?.toString() ?? json['nickname']?.toString() ?? '',
      nickname: json['nickname']?.toString(),
      mobile: json['mobile']?.toString(),
      avatar: json['avatar']?.toString(),
      isOnline: false,
    );
  }

  UserItem copyWith({bool? isOnline}) {
    return UserItem(
      id: id,
      userCode: userCode,
      name: name,
      nickname: nickname,
      mobile: mobile,
      avatar: avatar,
      isOnline: isOnline ?? this.isOnline,
    );
  }
}

/// 消息用户列表控制器
/// 负责获取所有用户并合并 WebSocket 在线状态，在线用户排在最前
class MessageUserController extends GetxController {
  final WebSocketService webSocketService = Get.find<WebSocketService>();

  /// 全部用户（来自 API）
  final RxList<UserItem> allUsers = <UserItem>[].obs;

  /// 排序后的用户列表（在线优先）
  final RxList<UserItem> sortedUsers = <UserItem>[].obs;

  /// 加载状态
  final RxBool isLoading = false.obs;

  /// 在线用户数量
  int get onlineCount => sortedUsers.where((u) => u.isOnline).length;

  @override
  void onInit() {
    super.onInit();
    // 监听 WebSocket 在线用户列表变化，自动更新排序
    ever(webSocketService.onLineUserList, (_) => _updateOnlineStatus());
    // 首次加载用户数据
    fetchUsers();
  }

  /// 从后端获取所有用户
  Future<void> fetchUsers() async {
    isLoading.value = true;
    try {
      final res = await UserApi.getUsers(page: 1, pageSize: 1000);
      // 后端 WrapResponseInterceptor 会把响应统一包装成 { code, message, data }
      // 真正的业务数据在 res['data'] 里，其中 data.list 才是用户列表
      final data = res['data'];
      final list = data is Map ? data['list'] : null;
      if (res['code'] == 200 && list != null) {
        // 当前登录用户（用于排除自己，不在列表中显示）
        // 注意：登录返回当前未带 id，故主要靠 userCode 匹配；id 作为兜底
        final currentUser = Get.find<AuthController>().userInfo;
        final currentId = currentUser?.id ?? '';
        allUsers.value = (list as List)
            .map((item) => UserItem.fromJson(item as Map<String, dynamic>))
            .where((user) {
              // 排除当前登录用户自己（id / userCode 任一匹配即排除）
              print('user.id=${user.id}, currentId=$currentId');
              if (user.id == currentId) {
                print('排除当前登录用户自己');
                 return false;  
              }
              return true;
            })
            .toList();
             _updateOnlineStatus();
      } else {
        debugPrint('获取用户列表返回异常: $res');
      }
    } catch (e) {
      debugPrint('获取用户列表失败: $e');
      Get.snackbar('提示', '获取用户列表失败: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// 根据当前 WebSocket 在线用户列表更新用户在线状态并重新排序
  void _updateOnlineStatus() {
    // 当前登录用户（用于排除自己，不在列表中显示）
    final currentUser = Get.find<AuthController>().userInfo;
    final currentId = currentUser?.id ?? '';
    final currentUserCode = currentUser?.userCode ?? '';
    debugPrint('[过滤自己] currentId=$currentId, currentUserCode=$currentUserCode');

    // 收集所有在线用户 ID
    final onlineIds = webSocketService.onLineUserList
        .map((u) => u.id)
        .toSet();

    // 合并在线状态，并排除当前登录用户自己（id / userCode 任一匹配即排除）
    final List<UserItem> users = allUsers.where((user) {
      if (currentId.isNotEmpty && user.id == currentId) return false;
      if (currentUserCode.isNotEmpty && user.userCode == currentUserCode) {
        return false;
      }
      return true;
    }).map((user) {
      return user.copyWith(isOnline: onlineIds.contains(user.id));
    }).toList();

    // 排序：在线用户排前面，再按名称排序
    users.sort((a, b) {
      if (a.isOnline && !b.isOnline) return -1;
      if (!a.isOnline && b.isOnline) return 1;
      return a.name.compareTo(b.name);
    });

    sortedUsers.value = users;
  }

  /// 下拉刷新
  Future<void> onRefresh() async {
    await fetchUsers();
  }

  /// 点击用户进入聊天
  void openChat(UserItem user) {
    Get.toNamed('/chat', arguments: {
      'userId': user.id,
      'userName': user.name,
      'userCode': user.userCode,
    });  }
}

