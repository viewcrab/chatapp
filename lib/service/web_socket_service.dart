import 'dart:async';

import 'package:get/get.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:itv/config/config.dart';

class UserDetailItem {
  String id;
  String userCode;
  String name;
  String? avatar;
  String? nickname;
  String? mobile;
  String? enabled;
  int? createTime;

  UserDetailItem({
    required this.id,
    required this.userCode,
    required this.name,
    this.avatar,
    this.nickname,
    this.mobile,
    this.enabled,
    this.createTime,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'userCode': userCode,
        'name': name,
        'avatar': avatar,
        'nickname': nickname,
        'mobile': mobile,
        'enabled': enabled,
        'createTime': createTime,
      };

  factory UserDetailItem.fromJson(Map<String, dynamic> json) => UserDetailItem(
        id: (json['id'] ?? json['userId'] ?? '').toString(),
        userCode: (json['userCode'] ?? '').toString(),
        name: (json['name'] ?? json['nickName'] ?? json['nickname'] ?? '')
            .toString(),
        avatar: json['avatar']?.toString(),
        nickname: (json['nickname'] ?? json['nickName'])?.toString(),
        mobile: json['mobile']?.toString(),
        enabled: json['enabled']?.toString(),
        createTime: json['createTime'] is int
            ? json['createTime']
            : int.tryParse(json['createTime']?.toString() ?? ''),
      );
}

class WebSocketService extends GetxService {
  IO.Socket? _socket;
  final String _url = CONFIG['apiUrl'];
  int _reconnectAttempts = 0;
  final int _maxReconnectAttempts = 5;
  final int _reconnectDelay = 1000;
  final RxBool isConnected = false.obs;
  final Rx<UserDetailItem?> userInfo = Rx<UserDetailItem?>(null);
  final RxList<UserDetailItem> onLineUserList = <UserDetailItem>[].obs;
  final List<Function(dynamic)> _messageListeners = [];
  final authController = Get.find<AuthController>();
  bool _connecting = false;
  String _token = '';

  @override
  void onInit() {
    super.onInit();
    connect();
  }

  @override
  void onClose() {
    close();
    super.onClose();
  }

  // 建立Socket.IO连接
  void connect() {
    try {
      if (_connecting) return;
      _connecting = true;

      _socket = IO.io(_url, <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': false,
        'reconnection': true,
        'reconnectionAttempts': _maxReconnectAttempts,
        'reconnectionDelay': _reconnectDelay,
        'timeout': 20000,
      });

      _socket!.connect();

      _socket!.onConnect((_) {
        print('Socket.IO连接已建立');
        isConnected.value = true;
        _connecting = false;
        _reconnectAttempts = 0;
        // 连接建立（含重连）后向服务端注册当前用户身份：
        // _setUserInfo 补发已缓存的 info；sendCurrentUserInfo 处理已登录但未注册的情况
        _setUserInfo();
        sendCurrentUserInfo();
      });

      _socket!.onDisconnect((_) {
        print('Socket.IO连接已关闭');
        isConnected.value = false;
        _connecting = false;
      });

      _socket!.onConnectError((data) {
        print('Socket.IO连接错误: $data');
        _connecting = false;
      });

      _socket!.on('message', (data) {
        print('收到Socket.IO消息: $data');
        _handleMessage(data);
        for (var listener in _messageListeners) {
          listener(data);
        }
      });

      _socket!.on('connected', (data) {
        print('Socket.IO连接成功: $data');
      });

      _socket!.on('pong', (data) {
        print('收到Pong响应: $data');
      });

      // 监听在线用户列表更新
      _socket!.on('onlineUsers', (data) {
        print('================================');
        if (data == null || data['users'] == null || !(data['users'] is List)) {
          return;
        }

        final List<dynamic> users = data['users'];
        final list = users
            .map((item) => UserDetailItem.fromJson(item))
            .where((item) => item.id != userInfo.value?.id)
            .toList();

        onLineUserList.value = list;
        print('在线用户列表: $list');

        _handleMessage(data);
        for (var listener in _messageListeners) {
          listener(data);
        }
      });
    } catch (error) {
      print('Socket.IO连接失败: $error');
      _attemptReconnect();
    }
  }

  // 尝试重连
  void _attemptReconnect() {
    if (_reconnectAttempts < _maxReconnectAttempts) {
      _reconnectAttempts++;
      print('尝试重连Socket.IO ($_reconnectAttempts/$_maxReconnectAttempts)...');

      Future.delayed(
        Duration(milliseconds: _reconnectDelay * _reconnectAttempts),
        () {
          connect();
        },
      );
    } else {
      print('Socket.IO重连失败，已达到最大尝试次数');
    }
  }

  // 发送消息
  void send(String event, dynamic message) {
    if (isConnected.value && _socket != null) {
      _socket!.emit(event, message);
    } else {
      print('Socket.IO未连接，无法发送消息');
    }
  }

  // 发送用户信息
  void sendUserInfo(UserDetailItem userInfoData, String token) {
    _token = token;
    userInfo.value = userInfoData;
    send('message', {
      'type': 'USER_INFO',
      'data': userInfoData.toJson(),
      'token': token,
    });
  }

  /// 用 authController 当前登录用户向 websocket 注册身份。
  /// 登录成功 / 连接建立（含重连）时调用。未连接时 info 会缓存，连接后由 _setUserInfo 补发。
  void sendCurrentUserInfo() {
    sendUserInfo(
      UserDetailItem(
        id: authController.userInfo?.id ??
            authController.id ??
            authController.userInfo?.userCode ??
            '',
        userCode: authController.userInfo?.userCode ?? '',
        name: authController.name ??
            authController.nickName ??
            authController.userInfo?.userCode ??
            '',
        avatar: authController.avatar,
      ),
      authController.token ?? '',
    );
  }

  void _setUserInfo() {
    if (userInfo.value == null || _token.isEmpty) return;
    send('message', {
      'type': 'USER_INFO',
      'data': userInfo.value!.toJson(),
      'token': _token,
    });
  }

  UserDetailItem? getUserInfo() {
    return userInfo.value;
  }

  List<UserDetailItem> getOnLineUserList() {
    return onLineUserList.value;
  }

  // 清除用户信息
  void clearUserInfo() {
    userInfo.value = null;
    if (isConnected.value) {
      send('message', {'type': 'CLEAR_USER_INFO'});
    }
  }

  // 发送聊天消息（支持文本/语音等）
  // sender/receiver 统一使用用户 id（与后端约定一致）
  // sender/senderName 由后端从 socket->userInfo 取，这里带上作为兜底
  void sendChatMessage(
    String content,
    String receiver,
    String receiverName, {
    String messageType = 'text',
    int? duration,
    String? audioUrl,
  }) {
    final me = userInfo.value;
    send('message', {
      'type': 'CHAT_MESSAGE',
      'content': content,
      'receiver': receiver,
      'receiverName': receiverName,
      'sender': me?.id ?? authController.userInfo?.id ?? '',
      'senderName': me?.name ??
          authController.name ??
          authController.nickName ??
          authController.userInfo?.userCode ??
          '',
      'messageType': messageType,
      if (duration != null) 'duration': duration,
      if (audioUrl != null) 'audioUrl': audioUrl,
    });
  }

  // 发送群聊消息（chatType='group'，receiver/groupId 用群 id）
  void sendGroupMessage(
    String content,
    String groupId, {
    String messageType = 'text',
    int? duration,
    String? audioUrl,
  }) {
    final me = userInfo.value;
    send('message', {
      'type': 'CHAT_MESSAGE',
      'chatType': 'group',
      'groupId': groupId,
      'content': content,
      'receiver': groupId,
      'sender': me?.id ?? authController.userInfo?.id ?? '',
      'senderName': me?.name ??
          authController.name ??
          authController.nickName ??
          authController.userInfo?.userCode ??
          '',
      'messageType': messageType,
      if (duration != null) 'duration': duration,
      if (audioUrl != null) 'audioUrl': audioUrl,
    });
  }

  // 获取聊天历史记录
  Future<dynamic> getChatHistory(
    String user1,
    String user2, {
    int limit = 30,
    int? beforeTime,
    int page = 1,
  }) {
    final completer = Completer<dynamic>();

    if (!isConnected.value || _socket == null) {
      completer.completeError(Exception('WebSocket not connected'));
      return completer.future;
    }

    final timeout = Timer(Duration(seconds: 10), () {
      completer.completeError(Exception('Request timeout'));
    });

    void handleResponse(dynamic data) {
      timeout.cancel();
      _socket?.off('getChatHistory-response', handleResponse);
      completer.complete(data);
    }

    _socket!.on('getChatHistory-response', handleResponse);
    _socket!.emit('getChatHistory', {
      'user1': user1,
      'user2': user2,
      'limit': limit,
      'beforeTime': beforeTime,
      'page': page,
    });

    return completer.future;
  }

  // 标记消息为已读
  Future<dynamic> markAsRead(String messageId) {
    final completer = Completer<dynamic>();

    if (!isConnected.value || _socket == null) {
      completer.completeError(Exception('WebSocket not connected'));
      return completer.future;
    }

    final timeout = Timer(Duration(seconds: 5), () {
      completer.completeError(Exception('Request timeout'));
    });

    void handleResponse(dynamic data) {
      timeout.cancel();
      _socket?.off('markAsRead-response', handleResponse);
      completer.complete(data);
    }

    _socket!.on('markAsRead-response', handleResponse);
    _socket!.emit('markAsRead', {'messageId': messageId});

    return completer.future;
  }

  // 获取未读消息数量
  Future<dynamic> getUnreadCount() {
    final completer = Completer<dynamic>();

    if (!isConnected.value || _socket == null) {
      completer.completeError(Exception('WebSocket not connected'));
      return completer.future;
    }

    final timeout = Timer(Duration(seconds: 5), () {
      completer.completeError(Exception('Request timeout'));
    });

    void handleResponse(dynamic data) {
      timeout.cancel();
      _socket?.off('getUnreadCount-response', handleResponse);
      completer.complete(data);
    }

    _socket!.on('getUnreadCount-response', handleResponse);
    _socket!.emit('getUnreadCount');

    return completer.future;
  }

  // 处理接收到的消息
  void _handleMessage(dynamic data) {
    try {
      final type = data['type'] as String?;

      switch (type) {
        case 'PING':
          send('ping', {'message': 'Ping'});
          break;
        case 'NOTIFICATION':
          print('收到通知: ${data['data']}');
          break;
        case 'CHAT_MESSAGE':
          print('收到聊天消息: $data');
          break;
        case 'ONLINE_USERS':
          print('在线用户列表更新: ${data['users']}');
          break;
        case 'UNREAD_MESSAGES':
          print('未读消息: ${data['data']}');
          break;
        case 'CHAT_HISTORY':
          print('聊天历史记录: ${data['messages']}');
          break;
        default:
          print('未知消息类型: $type');
      }
    } catch (error) {
      print('处理Socket.IO消息失败: $error');
    }
  }

  // 添加消息监听器
  Function() onMessage(Function(dynamic) listener) {
    _messageListeners.add(listener);
    return () {
      _messageListeners.remove(listener);
    };
  }

  // 添加在线用户监听器
  Function() onOnlineUsers(Function(List<UserDetailItem>) listener) {
    void handleMessage(dynamic data) {
      if (data['type'] == 'ONLINE_USERS') {
        final users = (data['users'] as List)
            .map((item) => UserDetailItem.fromJson(item))
            .toList();
        listener(users);
      }
    }

    _messageListeners.add(handleMessage);
    return () {
      _messageListeners.remove(handleMessage);
    };
  }

  // 添加未读消息监听器
  Function() onUnreadMessages(Function(List<dynamic>) listener) {
    void handleMessage(dynamic data) {
      if (data['type'] == 'UNREAD_MESSAGES') {
        listener(data['data']);
      }
    }

    _messageListeners.add(handleMessage);
    return () {
      _messageListeners.remove(handleMessage);
    };
  }

  // 发送 WebRTC 连接请求（发起方调用，Future 在对方接受/拒绝/超时后完成）
  Future<dynamic> sendWebRTCConnectRequest(String to,
      {String callType = 'video'}) {
    final completer = Completer<dynamic>();

    if (!isConnected.value || _socket == null) {
      completer.completeError(Exception('WebSocket not connected'));
      return completer.future;
    }

    late Timer timeout;
    void handleResponse(dynamic data) {
      timeout.cancel();
      _socket?.off('webrtc:response', handleResponse);
      completer.complete(data);
    }

    timeout = Timer(const Duration(seconds: 45), () {
      _socket?.off('webrtc:response', handleResponse);
      completer.completeError(Exception('Request timeout'));
    });

    _socket!.on('webrtc:response', handleResponse);
    _socket!.emit('webrtc:connect', {'to': to, 'callType': callType});

    return completer.future;
  }

  // 发送 WebRTC 连接响应（接收方调用）
  void sendWebRTCConnectResponse(String to, bool accepted, {String? reason}) {
    send('webrtc:response', {
      'to': to,
      'accepted': accepted,
      if (reason != null) 'reason': reason,
    });
  }

  // 发送 WebRTC 信令消息（offer/answer/ice-candidate）
  void sendWebRTCSignal(String to, String type, dynamic signal) {
    send('webrtc', {'to': to, 'type': type, 'signal': signal});
  }

  // 发送 WebRTC 挂断通知
  void sendWebRTCEnd(String to, int duration) {
    send('webrtc:end', {'to': to, 'duration': duration});
  }

  // 监听 WebRTC 信令消息（offer/answer/ice-candidate）
  Function() onWebRTCMessage(Function(dynamic) listener) {
    if (_socket == null) return () {};
    _socket!.on('webrtc', (data) => listener(data));
    return () {
      _socket?.off('webrtc');
    };
  }

  // 监听 WebRTC 连接请求（接收方监听来电）
  Function() onWebRTCConnectRequest(Function(dynamic) listener) {
    if (_socket == null) return () {};
    void handler(dynamic data) {
      if (data is Map && data['type'] == 'REQUEST') {
        listener(data);
      }
    }

    _socket!.on('webrtc:connect', handler);
    return () {
      _socket?.off('webrtc:connect', handler);
    };
  }

  // 监听 WebRTC 连接响应（保留兼容）
  Function() onWebRTCConnectResponse(Function(dynamic) listener) {
    if (_socket == null) return () {};
    void handler(dynamic data) {
      if (data is Map && data['type'] == 'RESPONSE') {
        listener(data);
      }
    }

    _socket!.on('webrtc:response', handler);
    return () {
      _socket?.off('webrtc:response', handler);
    };
  }

  // 监听 WebRTC 挂断通知
  Function() onWebRTCEnd(Function(dynamic) listener) {
    if (_socket == null) return () {};
    _socket!.on('webrtc:end', (data) => listener(data));
    return () {
      _socket?.off('webrtc:end');
    };
  }

  // 关闭Socket.IO连接
  void close() {
    if (_socket != null) {
      _socket!.disconnect();
      _socket!.dispose();
      _socket = null;
    }
    isConnected.value = false;
  }

  // 获取连接状态
  bool getConnectionStatus() {
    return isConnected.value;
  }
}

