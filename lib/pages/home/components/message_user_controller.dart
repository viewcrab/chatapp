// message_user_controller.dart
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:itv/api/chat.api.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/service/web_socket_service.dart';

/// 用户列表项（合并了在线状态）
///
/// 通讯录 tab 和最近会话 tab 共用此模型：
/// - 通讯录：只用基础字段（id/name/avatar/mobile/userCode/isOnline）
/// - 最近会话：额外用 lastContent/lastTime/unread 展示消息预览与未读
class UserItem {
  final String id;
  final String userCode;
  final String name;
  final String? nickname;
  final String? mobile;
  final String? avatar;
  final bool isOnline;
  // ↓ 最近会话相关字段（通讯录不填）
  final String? lastContent;
  final int? lastTime; // 秒级时间戳
  final int? unread;
  final String? lastMessageType; // NORMAL / VOICE
  // ↓ 会话类型与群聊字段
  final String? chatType; // 'single' | 'group'
  final int? memberCount; // 群成员数

  UserItem({
    required this.id,
    required this.userCode,
    required this.name,
    this.nickname,
    this.mobile,
    this.avatar,
    this.isOnline = false,
    this.lastContent,
    this.lastTime,
    this.unread,
    this.lastMessageType,
    this.chatType,
    this.memberCount,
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

  /// 从最近会话接口的 ConversationItem 构造
  factory UserItem.fromConversation(Map<String, dynamic> json) {
    final msgType = json['lastMessageType']?.toString() ?? 'NORMAL';
    return UserItem(
      id: json['peerId']?.toString() ?? '',
      userCode: json['peerUserCode']?.toString() ?? '',
      name: json['peerName']?.toString() ?? '',
      nickname: null,
      mobile: json['peerMobile']?.toString(),
      avatar: json['peerAvatar']?.toString(),
      isOnline: json['isOnline'] == true,
      lastContent: json['lastContent']?.toString() ?? '',
      lastTime: json['lastTime'] is int
          ? json['lastTime'] as int
          : int.tryParse(json['lastTime']?.toString() ?? '') ?? 0,
      unread: json['unread'] is int
          ? json['unread'] as int
          : int.tryParse(json['unread']?.toString() ?? '') ?? 0,
      lastMessageType: msgType,
      chatType: json['chatType']?.toString(),
      memberCount: json['memberCount'] is int
          ? json['memberCount'] as int
          : int.tryParse(json['memberCount']?.toString() ?? ''),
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
      lastContent: lastContent,
      lastTime: lastTime,
      unread: unread,
      lastMessageType: lastMessageType,
      chatType: chatType,
      memberCount: memberCount,
    );
  }
}

/// 消息 tab 控制器
/// 数据源：GET /api/chat/recent-conversations（最近历史对话人，按最近消息时间倒序）
/// 后端返回里已带 isOnline，本地无需再监听 WebSocket 在线列表做重排
///
/// 实时更新：监听 WebSocket CHAT_MESSAGE / CHAT_MESSAGE_SUCCESS 事件，
/// 收/发消息时本地把对应会话置顶并更新预览/未读，无需重新拉接口。
class MessageUserController extends GetxController {
  final WebSocketService webSocketService = Get.find<WebSocketService>();

  /// 最近对话人列表
  final RxList<UserItem> sortedUsers = <UserItem>[].obs;

  /// 加载状态
  final RxBool isLoading = false.obs;

  /// WebSocket 消息监听取消函数
  void Function()? _wsListenerUnsub;

  /// 在线用户列表变化订阅（ever 返回的 Worker，onClose 时 dispose）
  Worker? _onlineWorker;

  /// 在线用户数量
  int get onlineCount => sortedUsers.where((u) => u.isOnline).length;

  @override
  void onInit() {
    super.onInit();
    fetchRecentConversations();
    _bindWebSocketListener();
    _bindOnlineListener();
  }

  @override
  void onClose() {
    _wsListenerUnsub?.call();
    _wsListenerUnsub = null;
    _onlineWorker?.dispose();
    _onlineWorker = null;
    super.onClose();
  }

  /// 监听在线用户列表变化：实时更新 sortedUsers 里每个用户的 isOnline 标记
  /// 后端在用户上/下线时会广播 ONLINE_USERS 事件，WebSocketService 更新 onLineUserList，
  /// 这里同步更新列表标记，无需重新拉接口
  void _bindOnlineListener() {
    _onlineWorker = ever(webSocketService.onLineUserList,
        (List<UserDetailItem> onlineUsers) {
      final onlineIds = onlineUsers.map((u) => u.id).toSet();
      bool changed = false;
      for (int i = 0; i < sortedUsers.length; i++) {
        final u = sortedUsers[i];
        final shouldBeOnline = onlineIds.contains(u.id);
        if (u.isOnline != shouldBeOnline) {
          sortedUsers[i] = u.copyWith(isOnline: shouldBeOnline);
          changed = true;
        }
      }
      // changed 仅用于调试，RxList 会自动通知 UI
      if (changed) {
        debugPrint('[MsgTab] 在线状态更新: ${onlineIds.length} 人在线');
      }
    });
  }

  /// 监听 WebSocket 消息：收/发消息时实时置顶最近会话
  void _bindWebSocketListener() {
    _wsListenerUnsub = webSocketService.onMessage((dynamic data) {
      try {
        if (data is! Map) return;
        final map = Map<String, dynamic>.from(data);
        final type = map['type']?.toString();
        if (type == 'CHAT_MESSAGE' || type == 'CHAT_MESSAGE_SUCCESS') {
          _upsertConversation(map, isSelf: type == 'CHAT_MESSAGE_SUCCESS');
        }
      } catch (e) {
        debugPrint('[MsgTab] onMessage 处理失败: $e');
      }
    });
  }

  /// 收/发消息后更新最近会话列表
  /// - 算出对端 peerId（非自己的那个）
  /// - 已在列表 → 更新预览/时间，移到第一位
  /// - 不在列表 → 构造新 UserItem 插入第一位
  /// - 对方发来的（CHAT_MESSAGE 且 sender != me）→ unread + 1
  void _upsertConversation(Map<String, dynamic> map, {required bool isSelf}) {
    final currentUser = Get.find<AuthController>().userInfo;
    final myId = currentUser?.id ?? '';

    // 群聊消息：会话 id 用 groupId
    if (map['chatType']?.toString() == 'group') {
      _upsertGroupConversation(map, myId: myId, isSelf: isSelf);
      return;
    }

    final sender = map['sender']?.toString() ?? '';
    final receiver = map['receiver']?.toString() ?? '';
    final peerId = sender == myId ? receiver : sender;
    if (peerId.isEmpty || peerId == myId) return;

    final content = map['content']?.toString() ?? '';
    final msgType = (map['messageType']?.toString() == 'audio')
        ? 'VOICE'
        : 'NORMAL';
    final preview = msgType == 'VOICE' ? '[语音]' : content;
    final ts = (map['createTime'] as int?) ??
        (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    // 对端名字：自己发的消息取 receiverName，对方发的取 senderName
    final peerName = isSelf
        ? (map['receiverName']?.toString() ?? '')
        : (map['senderName']?.toString() ?? '');

    final idx = sortedUsers.indexWhere((u) => u.id == peerId);
    if (idx >= 0) {
      final existing = sortedUsers[idx];
      final updated = UserItem(
        id: existing.id,
        userCode: existing.userCode,
        name: existing.name,
        nickname: existing.nickname,
        mobile: existing.mobile,
        avatar: existing.avatar,
        isOnline: existing.isOnline,
        lastContent: preview,
        lastTime: ts,
        unread: isSelf ? existing.unread : (existing.unread ?? 0) + 1,
        lastMessageType: msgType,
        chatType: existing.chatType,
        memberCount: existing.memberCount,
      );
      sortedUsers.removeAt(idx);
      sortedUsers.insert(0, updated);
    } else {
      // 不在列表里，构造新条目插入第一位
      sortedUsers.insert(
        0,
        UserItem(
          id: peerId,
          userCode: '',
          name: peerName,
          nickname: null,
          mobile: null,
          avatar: null,
          isOnline: false,
          lastContent: preview,
          lastTime: ts,
          unread: isSelf ? 0 : 1,
          lastMessageType: msgType,
        ),
      );
    }
  }

  /// 群聊会话实时更新（消息里不带群名，新条目用「群聊」占位，下次刷新修正）
  void _upsertGroupConversation(
    Map<String, dynamic> map, {
    required String myId,
    required bool isSelf,
  }) {
    final groupId = map['groupId']?.toString() ?? '';
    if (groupId.isEmpty) return;

    final content = map['content']?.toString() ?? '';
    final msgType = (map['messageType']?.toString() == 'audio')
        ? 'VOICE'
        : 'NORMAL';
    final preview = msgType == 'VOICE' ? '[语音]' : content;
    final ts = (map['createTime'] as int?) ??
        (DateTime.now().millisecondsSinceEpoch ~/ 1000);

    final idx = sortedUsers.indexWhere((u) => u.id == groupId);
    if (idx >= 0) {
      final existing = sortedUsers[idx];
      final updated = UserItem(
        id: existing.id,
        userCode: existing.userCode,
        name: existing.name,
        nickname: existing.nickname,
        mobile: existing.mobile,
        avatar: existing.avatar,
        isOnline: existing.isOnline,
        lastContent: preview,
        lastTime: ts,
        unread: isSelf ? existing.unread : (existing.unread ?? 0) + 1,
        lastMessageType: msgType,
        chatType: 'group',
        memberCount: existing.memberCount,
      );
      sortedUsers.removeAt(idx);
      sortedUsers.insert(0, updated);
    } else {
      sortedUsers.insert(
        0,
        UserItem(
          id: groupId,
          userCode: '',
          name: '群聊',
          nickname: null,
          mobile: null,
          avatar: null,
          isOnline: false,
          lastContent: preview,
          lastTime: ts,
          unread: isSelf ? 0 : 1,
          lastMessageType: msgType,
          chatType: 'group',
        ),
      );
    }
  }

  /// 拉取最近对话人列表
  Future<void> fetchRecentConversations() async {
    isLoading.value = true;
    try {
      final res = await ChatApi.getRecentConversations(page: 1, pageSize: 50);
      final data = res['data'];
      final list = data is Map ? data['list'] : null;
      if (res['code'] == 200 && list != null) {
        final currentUser = Get.find<AuthController>().userInfo;
        final currentId = currentUser?.id ?? '';
        sortedUsers.value = (list as List)
            .map((item) => UserItem.fromConversation(item as Map<String, dynamic>))
            .where((user) => user.id != currentId)
            .toList();
      } else {
        debugPrint('获取最近对话人返回异常: $res');
      }
    } catch (e) {
      debugPrint('获取最近对话人失败: $e');
      Get.snackbar('提示', '获取最近对话人失败: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// 下拉刷新
  Future<void> onRefresh() async {
    await fetchRecentConversations();
  }

  /// 点击用户进入聊天；群聊会话跳转带 groupId
  void openChat(UserItem user) {
    if (user.chatType == 'group') {
      Get.toNamed('/chat', arguments: {
        'groupId': user.id,
        'groupName': user.name,
      });
    } else {
      Get.toNamed('/chat', arguments: {
        'userId': user.id,
        'userName': user.name,
        'userCode': user.userCode,
      });
    }
  }
}

