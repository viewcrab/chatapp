import 'dart:async';
import 'dart:io' if (dart.library.html) 'dart:html';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ScrollController, WidgetsBinding, Curves;
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/api/chat.api.dart';
import 'package:itv/config/config.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/service/web_socket_service.dart';
/// 聊天消息类型
enum ChatMessageType {
  text,  // 文本
  audio, // 语音
}

/// 单条聊天消息
class ChatMessage {
  final String id;           // 本地生成的唯一 ID
  final String content;      // 文本内容 / 语音文件路径
  final ChatMessageType type;
  final String sender;       // 发送者用户 id
  final String receiver;     // 接收者用户 id
  final String senderName;   // 发送者名称（显示用）
  final String? audioUrl;    // 语音远程 URL（可选）
  final int? duration;       // 语音时长（秒）
  final int timestamp;       // 创建时间（秒级时间戳）
  final bool isSelf;         // 是否是自己发送
  final bool sending;        // 是否正在发送中
  final String? error;       // 发送失败原因

  ChatMessage({
    required this.id,
    required this.content,
    required this.type,
    required this.sender,
    required this.receiver,
    required this.senderName,
    this.audioUrl,
    this.duration,
    required this.timestamp,
    required this.isSelf,
    this.sending = false,
    this.error,
  });
}

/// 聊天页面控制器
/// 管理：消息列表、发送/接收文本和语音、加载历史记录、录音权限
class ChatController extends GetxController {
  // ==================== 依赖 ====================
  final WebSocketService webSocketService = Get.find<WebSocketService>();
  final AuthController authController = Get.find<AuthController>();
  final time = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toInt();
  // ==================== 对话对方信息（从路由 arguments 传入） ====================
  bool isGroup = false; // 是否群聊
  String peerUserId = '';
  String peerUserName = '';
  String peerUserCode = ''; // 仅用于日志展示，不参与消息收发
  String groupId = ''; // 群聊时有效
  String groupName = ''; // 群聊时有效

  // ==================== 当前登录用户 ====================
  // 统一使用用户 id 作为 sender / receiver
  String get myUserId => authController.userInfo?.id ?? '';
  String get myUserName => authController.name ?? authController.nickName ?? '';

  // 当前会话的目标 id：单聊=对方 userId，群聊=groupId
  String get _targetId => isGroup ? groupId : peerUserId;

  // ==================== 响应式状态 ====================
  final RxList<ChatMessage> messages = <ChatMessage>[].obs;
  final RxBool isLoadingHistory = false.obs;
  final RxBool hasMoreHistory = true.obs;
  final RxBool loadError = false.obs; // 加载失败，UI 显示重试按钮
  final RxInt page = 1.obs;
  final RxInt pageSize = 30.obs;
  // 加载更多前的消息数，供 UI 保持滚动位置（不跳到底部）
  final RxInt previousMessageCount = 0.obs;

  // 是否需要滚动到底部（首屏加载、发送消息、收到对方消息时触发）
  final RxBool shouldScrollToBottom = true.obs;
  // 加载更多历史后需要保持的位置（加载前最后一条消息的 index）
  final RxInt scrollAnchorIndex = (-1).obs;

  // 最早一条消息的时间（分页加载的依据）
  final int _oldestTime =DateTime.now().millisecondsSinceEpoch ~/ 1000;

  // 历史记录重试参数
  static const int _maxRetryCount = 3;
  static const Duration _retryDelay = Duration(seconds: 2);

  // 录音相关
  final RxBool isRecording = false.obs;
  final RxInt recordingDuration = 0.obs;
  final RxBool hasMicPermission = false.obs;

  // 语音播放：当前正在播放的消息 ID
  final RxnString _playingId = RxnString();
  String? get playingId => _playingId.value;

  // ==================== 内部状态 ====================
  StreamSubscription? _wsMessageSub;
  Timer? _recordTimer;
  DateTime? _recordStartTime;
  String? _currentRecordPath;
  Function()? _wsListenerUnsub;
  Worker? _scrollWorker; // ever 订阅，需要在 onClose 中 dispose

  // 录音 / 播放器实例（lazy 也可，这里随 controller 生命周期）
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription? _playerSub;

  // 滚动控制器（供 UI 层 ListView 使用）
  late final ScrollController scrollController;
  // 加载更多前记录的滚动位置（参考 PC 端 useLayoutEffect 的保持位置逻辑）
  // 公式：newOffset = newMaxScrollExtent - oldMaxScrollExtent + oldOffset
  double? _oldMaxScrollExtent;
  double? _oldScrollOffset;
  // 标记 controller 是否已初始化完成，防止 build 重建时的竞争
  bool _isInitialized = false;

  // ==================== 生命周期 ====================

  @override
  void onInit() {
    super.onInit();

    // 防止 build 重建时重复初始化（Get.put 在 build 中会触发多次 onInit）
    if (_isInitialized) return;
    _isInitialized = true;

    // 从路由 arguments 读取对方信息；带 groupId 则为群聊
    final args = Get.arguments as Map<String, dynamic>? ?? {};
    final gid = args['groupId']?.toString() ?? '';
    isGroup = gid.isNotEmpty;
    if (isGroup) {
      groupId = gid;
      groupName =
          args['groupName']?.toString() ?? args['userName']?.toString() ?? '群聊';
    } else {
      peerUserId = args['userId']?.toString() ?? '';
      peerUserName = args['userName']?.toString() ?? '用户';
      peerUserCode = args['userCode']?.toString() ?? '';
    }

    debugPrint(isGroup
        ? '[Chat] 进入群聊 $groupName groupId=$groupId'
        : '[Chat] 与 $peerUserName 建立对话 userCode=$peerUserCode');

    // 初始化滚动控制器
    scrollController = ScrollController();

    // 监听 shouldScrollToBottom：为 true 时在下一帧滚动到底部
    _scrollWorker = ever(shouldScrollToBottom, (bool need) {
      if (!need) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // 检查 controller 是否已关闭，防止 LateInitializationError
        if (!_isInitialized) return;
        if (scrollController.hasClients) {
          scrollController.animateTo(
            scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
        shouldScrollToBottom.value = false;
      });
    });

    _bindWebSocketListener();
    _loadHistoryIfNeeded();
    // 进入聊天页即视为已读：批量标记该 peer 的未读消息
    _markConversationRead();
  }

  @override
  void onClose() {
    _isInitialized = false;
    // 取消 ever 订阅
    _scrollWorker?.dispose();
    _scrollWorker = null;
    // 取消 WebSocket 消息监听
    _wsListenerUnsub?.call();
    _wsListenerUnsub = null;
    _wsMessageSub?.cancel();
    _recordTimer?.cancel();
    _recordTimer = null;
    // 释放录音 / 播放器
    _playerSub?.cancel();
    _playerSub = null;
    _player.dispose();
    _recorder.dispose();
    // 释放滚动控制器
    scrollController.dispose();
    super.onClose();
  }

  // ==================== WebSocket 监听 ====================

  void _bindWebSocketListener() {
    _wsListenerUnsub = webSocketService.onMessage((dynamic data) {
      try {
        if (data == null || data is! Map) return;
        final map = Map<String, dynamic>.from(data);
        final type = map['type']?.toString();

        // 1) 对方发来的聊天消息 / 广播给我的消息
        if (type == 'CHAT_MESSAGE') {
          _handleIncomingChat(map);
        }
        // 2) 自己发送的消息 ACK（带 DB id），将本地临时消息标记已发送并替换为真实 id
        else if (type == 'CHAT_MESSAGE_SUCCESS') {
          _handleSendSuccess(map);
        }
        // 3) 服务端推送的历史记录响应（通过 getChatHistory 走 on / getChatHistory-response 分支）
        //   这里预留扩展
      } catch (e) {
        debugPrint('[Chat] onMessage 处理失败: $e');
      }
    });
  }

  /// 处理自己发送消息的 ACK：把本地 sending 置为 false、用真实 DB id 替换临时 id
  /// 返回是否匹配到本设备的 pending 消息（false 表示消息来自其他设备，多端登录回显）
  bool _handleSendSuccess(Map<String, dynamic> map) {
    final sender = map['sender']?.toString() ?? '';
    final receiver = map['receiver']?.toString() ?? '';
    final content = map['content']?.toString() ?? '';
    final newId = map['id']?.toString();
    // sender/receiver 统一用 id 匹配（单聊=对方 id，群聊=群 id）
    final isPeerMsg = (sender == myUserId && receiver == _targetId);
    if (!isPeerMsg) return false;

    // 找到同一条（sender+receiver+content+sending=true），替换 id 并清除 sending
    final idx = messages.lastIndexWhere((m) =>
        m.sending &&
        m.isSelf &&
        m.sender == myUserId &&
        m.receiver == _targetId &&
        m.content == content);
    if (idx < 0) return false;
    final old = messages[idx];
    messages[idx] = ChatMessage(
      id: newId ?? old.id,
      content: old.content,
      type: old.type,
      sender: old.sender,
      receiver: old.receiver,
      senderName: old.senderName,
      audioUrl: map['audioUrl']?.toString() ?? old.audioUrl,
      duration: (map['duration'] as int?) ?? old.duration,
      timestamp: (map['createTime'] as int?) ?? old.timestamp,
      isSelf: true,
      sending: false,
    );
    return true;
  }

  /// 处理对方发来的聊天消息；如果是我自己发的消息 echo（socket.io 广播回来），直接丢弃
  void _handleIncomingChat(Map<String, dynamic> map) {
    // 群聊消息单独处理
    if (map['chatType']?.toString() == 'group') {
      _handleIncomingGroup(map);
      return;
    }

    final sender = map['sender']?.toString() ?? map['from']?.toString() ?? '';
    final receiver = map['receiver']?.toString() ?? map['to']?.toString() ?? '';

    // 只处理"对方发给我"或"我发给对方"的消息（sender/receiver 用 id 匹配）
    final isPeerMsg = (sender == peerUserId && receiver == myUserId) ||
        (sender == myUserId && receiver == peerUserId);
    if (!isPeerMsg) return;

    // 如果是自己发的消息的 echo（通常由 CHAT_MESSAGE_SUCCESS 来确认）
    if (sender == myUserId) {
      final newId = map['id']?.toString() ?? '';
      if (newId.isNotEmpty && messages.any((m) => m.id == newId)) return;
      // 先尝试匹配本设备 pending 消息（CHAT_MESSAGE_SUCCESS 可能没收到，补一次成功确认）
      if (_handleSendSuccess(map)) return;
      // 没有匹配到 pending：消息来自其他设备（多端登录），当作一条新的已发送消息加入
      final msgType = (map['messageType']?.toString() == 'audio')
          ? ChatMessageType.audio
          : ChatMessageType.text;
      _appendMessage(ChatMessage(
        id: newId.isNotEmpty ? newId : _genId(),
        content: map['content']?.toString() ?? '',
        type: msgType,
        sender: sender,
        receiver: receiver,
        senderName: myUserName,
        audioUrl: map['audioUrl']?.toString(),
        duration: map['duration'] as int?,
        timestamp: (map['createTime'] as int?) ??
            (map['timestamp'] as int?) ??
            (DateTime.now().millisecondsSinceEpoch ~/ 1000),
        isSelf: true,
        sending: false,
      ));
      return;
    }

    final msgType = (map['messageType']?.toString() == 'audio')
        ? ChatMessageType.audio
        : ChatMessageType.text;

    final isSelf = sender == myUserId;

    final msg = ChatMessage(
      id: map['id']?.toString() ?? _genId(),
      content: map['content']?.toString() ?? '',
      type: msgType,
      sender: sender,
      receiver: receiver,
      senderName: map['senderName']?.toString() ??
          (isSelf ? myUserName : peerUserName),
      audioUrl: map['audioUrl']?.toString(),
      duration: map['duration'] as int?,
      timestamp: (map['createTime'] as int?) ??
          (map['timestamp'] as int?) ??
          (DateTime.now().millisecondsSinceEpoch ~/ 1000),
      isSelf: isSelf,
    );

    _appendMessage(msg);
    // 收到对方消息后滚动到底部
    if (!isSelf) {
      shouldScrollToBottom.value = true;
      // 在当前聊天页收到对方新消息，立即标记已读（避免未读数不准）
      _markConversationRead();
    }
  }

  /// 处理收到的群聊消息；如果是我自己发的 echo，交给 ACK 处理
  void _handleIncomingGroup(Map<String, dynamic> map) {
    final msgGroupId = map['groupId']?.toString() ?? '';
    if (!isGroup || msgGroupId != groupId) return;

    final sender = map['sender']?.toString() ?? '';
    if (sender == myUserId) {
      final newId = map['id']?.toString() ?? '';
      if (newId.isNotEmpty && messages.any((m) => m.id == newId)) return;
      // 先尝试匹配本设备 pending 消息；没匹配到说明来自其他设备，作为新消息加入
      if (_handleSendSuccess(map)) return;
      final msgType = (map['messageType']?.toString() == 'audio')
          ? ChatMessageType.audio
          : ChatMessageType.text;
      _appendMessage(ChatMessage(
        id: newId.isNotEmpty ? newId : _genId(),
        content: map['content']?.toString() ?? '',
        type: msgType,
        sender: sender,
        receiver: msgGroupId,
        senderName: map['senderName']?.toString() ?? myUserName,
        audioUrl: map['audioUrl']?.toString(),
        duration: map['duration'] as int?,
        timestamp: (map['createTime'] as int?) ??
            (map['timestamp'] as int?) ??
            (DateTime.now().millisecondsSinceEpoch ~/ 1000),
        isSelf: true,
        sending: false,
      ));
      return;
    }

    final msgType = (map['messageType']?.toString() == 'audio')
        ? ChatMessageType.audio
        : ChatMessageType.text;

    final msg = ChatMessage(
      id: map['id']?.toString() ?? _genId(),
      content: map['content']?.toString() ?? '',
      type: msgType,
      sender: sender,
      receiver: msgGroupId,
      senderName: map['senderName']?.toString() ?? '',
      audioUrl: map['audioUrl']?.toString(),
      duration: map['duration'] as int?,
      timestamp: (map['createTime'] as int?) ??
          (map['timestamp'] as int?) ??
          (DateTime.now().millisecondsSinceEpoch ~/ 1000),
      isSelf: false,
    );

    _appendMessage(msg);
    shouldScrollToBottom.value = true;
    _markGroupRead();
  }

  /// 批量标记与 peerUserId 的未读消息为已读
  Future<void> _markConversationRead() async {
    if (peerUserId.isEmpty) return;
    try {
      await ChatApi.markConversationRead(peerUserId);
    } catch (e) {
      debugPrint('[Chat] 标记已读失败: $e');
    }
  }

  /// 标记群聊已读
  Future<void> _markGroupRead() async {
    if (!isGroup || groupId.isEmpty) return;
    try {
      await ChatApi.markGroupRead(groupId);
    } catch (e) {
      debugPrint('[Chat] 群聊标记已读失败: $e');
    }
  }

  // ==================== 历史记录 ====================

  /// 带重试的历史记录拉取（参考 PC 端 fetchChatHistoryWithRetry）
  Future<Map<String, dynamic>?> _fetchChatHistoryWithRetry({
    required int retryCount,
  }) async {
    try {
      if (isGroup) {
        final res = await ChatApi.getGroupHistory(
          groupId,
          page: page.value,
          pageSize: pageSize.value,
          beforeTime: _oldestTime,
        );
        // ChatApi 返回 {code,message,data}，data 即历史对象
        final data = res['data'];
        return data is Map ? Map<String, dynamic>.from(data) : null;
      }
      return await webSocketService.getChatHistory(
        myUserId,
        peerUserId,
        limit: pageSize.value,
        beforeTime: _oldestTime,
        page: page.value,
      );
    } catch (e) {
      debugPrint('[Chat] 获取历史记录失败(第${retryCount + 1}次): $e');
      if (retryCount < _maxRetryCount) {
        debugPrint('[Chat] ${retryCount + 1}秒后重试...');
        await Future.delayed(_retryDelay);
        return _fetchChatHistoryWithRetry(retryCount: retryCount + 1);
      }
      rethrow;
    }
  }

  /// 首屏加载历史记录
  Future<void> _loadHistoryIfNeeded() async {
    if (messages.isNotEmpty) return;
    if (_targetId.isEmpty || myUserId.isEmpty) {
      debugPrint('[Chat] 会话 id 缺失，跳过拉取历史');
      return;
    }
    await loadHistory();
  }

  /// 拉取聊天历史记录
  /// - 首屏加载后自动滚动到底部
  /// - 加载更多历史后设置 scrollAnchorIndex，供 UI 保持滚动位置（不跳到底部）
  Future<void> loadHistory() async {
    if (isLoadingHistory.value) return;
    if (!hasMoreHistory.value && page.value > 1) return;

    final bool isFirstPage = page.value == 1;
    // 加载更多前记录当前消息数，用于计算锚点位置
    final int prevCount = messages.length;
    previousMessageCount.value = prevCount;

    // 加载更多前记录滚动位置（参考 PC 端 useLayoutEffect）
    // 公式：newOffset = newMax - oldMax + oldOffset
    if (!isFirstPage && scrollController.hasClients) {
      _oldMaxScrollExtent = scrollController.position.maxScrollExtent;
      _oldScrollOffset = scrollController.offset;
    }

    isLoadingHistory.value = true;
    loadError.value = false;

    try {
      final res = await _fetchChatHistoryWithRetry(retryCount: 0);
      if (res == null) {
        hasMoreHistory.value = false;
        return;
      }

      final resMap = Map<String, dynamic>.from(res as Map);
      final listRaw = resMap['messages'] ?? resMap['list'] ?? resMap['data'];

      if (listRaw == null || listRaw is! List || listRaw.isEmpty) {
        hasMoreHistory.value = false;
        // 首屏没有历史记录也要解除加载状态
        if (isFirstPage) shouldScrollToBottom.value = false;
        return;
      }

      final list = List<Map<String, dynamic>>.from(listRaw);

      final newMsgs = list.map((raw) {
        final sender = raw['sender']?.toString() ?? raw['from']?.toString() ?? '';
        final msgType = raw['messageType']?.toString() == 'audio'
            ? ChatMessageType.audio
            : ChatMessageType.text;
        final isSelf = sender == myUserId;
        return ChatMessage(
          id: raw['id']?.toString() ?? _genId(),
          content: raw['content']?.toString() ?? '',
          type: msgType,
          sender: sender,
          receiver: raw['receiver']?.toString() ?? raw['to']?.toString() ?? '',
          senderName: raw['senderName']?.toString() ??
              (isSelf ? myUserName : peerUserName),
          audioUrl: raw['audioUrl']?.toString(),
          duration: raw['duration'] as int?,
          timestamp: (raw['createTime'] as int?) ??
              (raw['create_time'] as int?) ??
              (raw['timestamp'] as int?) ??
              (DateTime.now().millisecondsSinceEpoch ~/ 1000),
          isSelf: isSelf,
        );
      }).toList();

      // 消息按时间正序：最早的在头部，最新的在尾部
      newMsgs.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // 新拉取的"旧消息"追加到头部
      messages.insertAll(0, newMsgs);

      // 加载更多后保持滚动位置（参考 PC 端 useLayoutEffect 的保持位置逻辑）
      // 公式：newOffset = newMaxScrollExtent - oldMaxScrollExtent + oldOffset
      if (!isFirstPage &&
          _oldMaxScrollExtent != null &&
          _oldScrollOffset != null &&
          scrollController.hasClients) {
        final oldMax = _oldMaxScrollExtent!;
        final oldOffset = _oldScrollOffset!;
        _oldMaxScrollExtent = null;
        _oldScrollOffset = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_isInitialized || !scrollController.hasClients) return;
          final newMax = scrollController.position.maxScrollExtent;
          // 保持视觉位置：滚动到 加载前位置 + 新增内容高度
          scrollController.jumpTo(newMax - oldMax + oldOffset);
        });
      }

      if (newMsgs.length < pageSize.value) {
        hasMoreHistory.value = false;
      }

      // 首屏加载成功后滚动到底部
      if (isFirstPage) {
        shouldScrollToBottom.value = true;
      }

      page.value += 1;
    } catch (e) {
      debugPrint('[Chat] 拉取历史记录失败: $e');
      loadError.value = true;
    } finally {
      isLoadingHistory.value = false;
    }
  }

  // ==================== 发送文本消息 ====================

  Future<void> sendText(String content) async {
    final text = content.trim();
    if (text.isEmpty) return;
    if (_targetId.isEmpty) {
      Get.snackbar('提示', isGroup ? '群 id 为空，无法发送' : '对方 userId 为空，无法发送');
      return;
    }

    final msg = ChatMessage(
      id: _genId(),
      content: text,
      type: ChatMessageType.text,
      sender: myUserId,
      receiver: _targetId,
      senderName: myUserName,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      isSelf: true,
      sending: true,
    );
    _appendMessage(msg);
    // 发送消息后滚动到底部
    shouldScrollToBottom.value = true;

    try {
      // receiver 用对方用户 id / 群 id
      if (isGroup) {
        webSocketService.sendGroupMessage(text, groupId);
      } else {
        webSocketService.sendChatMessage(text, peerUserId, peerUserName);
      }
      // 标记已发送（发送成功确认可选，这里只移除 sending）
      _updateMessageStatus(msg.id, sending: false);
    } catch (e) {
      debugPrint('[Chat] 文本发送失败: $e');
      _updateMessageStatus(msg.id, sending: false, error: '$e');
    }
  }

  // ==================== 语音录制 / 发送 ====================

  /// 请求麦克风权限
  Future<bool> requestMicPermission() async {
    final status = await Permission.microphone.request();
    hasMicPermission.value = status.isGranted;
    if (!status.isGranted) {
      Get.snackbar('提示', '未授予麦克风权限，无法发送语音');
    }
    return status.isGranted;
  }

  /// 开始录音（长按开始）
  Future<bool> startRecording() async {
    if (isRecording.value) return false;
    if (!await requestMicPermission()) return false;
    if (_targetId.isEmpty) return false;

    // 注意：不同平台需要不同的录音实现。
    // 这里使用占位——通过文件写入空文件作为录音路径，保证状态/逻辑正常。
    // 若要真正录音，请引入 record 包，并替换下面的 _doStart / _doStop 实现。
    try {
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      _currentRecordPath = '${dir.path}/audio_$ts.m4a';
      _recordStartTime = DateTime.now();
      isRecording.value = true;
      recordingDuration.value = 0;

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        recordingDuration.value =
            DateTime.now().difference(_recordStartTime!).inSeconds;
        if (recordingDuration.value >= 60) {
          // 最多录 60 秒自动停止
          stopRecordingAndSend();
        }
      });

      await _doStartRecording(_currentRecordPath!);
      return true;
    } catch (e) {
      debugPrint('[Chat] 开始录音失败: $e');
      _cleanupRecording();
      return false;
    }
  }

  /// 停止录音并发送：先上传转永久，再以 audio 消息发送
  Future<void> stopRecordingAndSend() async {
    if (!isRecording.value) return;
    final duration = recordingDuration.value;
    final path = _currentRecordPath;
    await _doStopRecording();
    _recordTimer?.cancel();
    _recordTimer = null;
    isRecording.value = false;

    if (path == null) return;
    // 过短的录音直接丢弃
    if (duration < 1) {
      _cleanupRecording();
      Get.snackbar('提示', '录音时间太短');
      return;
    }

    // 本地临时消息先入列（audioUrl 待上传回填），sending=true
    final msg = ChatMessage(
      id: _genId(),
      content: path,
      type: ChatMessageType.audio,
      sender: myUserId,
      receiver: _targetId,
      senderName: myUserName,
      duration: duration,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      isSelf: true,
      sending: true,
    );
    _appendMessage(msg);
    shouldScrollToBottom.value = true;

    try {
      // 1) 上传语音到服务器并转永久，得到 /api/file/perm-stream/{id}
      final audioUrl = await CommonApi.uploadAudioPermanent(File(path));
      // 2) 回填本地消息的 audioUrl/content，便于上传完成即可本地试听
      _updateMessageAudio(msg.id, audioUrl: audioUrl, content: audioUrl);
      // 3) 经 WebSocket 发送语音消息（messageType=audio + audioUrl + duration）
      if (isGroup) {
        webSocketService.sendGroupMessage(
          audioUrl,
          groupId,
          messageType: 'audio',
          duration: duration,
          audioUrl: audioUrl,
        );
      } else {
        webSocketService.sendChatMessage(
          audioUrl,
          peerUserId,
          peerUserName,
          messageType: 'audio',
          duration: duration,
          audioUrl: audioUrl,
        );
      }
      // 等服务端 CHAT_MESSAGE_SUCCESS 再置为发送成功，这里不提前置位
    } catch (e) {
      debugPrint('[Chat] 语音发送失败: $e');
      _updateMessageStatus(msg.id, sending: false, error: '$e');
    } finally {
      _cleanupRecording();
    }
  }

  /// 取消录音（滑出按钮范围）：丢弃录音文件，不入列不发送
  Future<void> cancelRecording() async {
    if (!isRecording.value) return;
    try {
      await _recorder.cancel();
    } catch (e) {
      debugPrint('[Chat] cancel 录音失败: $e');
    }
    _recordTimer?.cancel();
    _recordTimer = null;
    isRecording.value = false;
    _cleanupRecording();
  }

  void _cleanupRecording() {
    // 临时文件保留用于回放（不复用），仅清空引用
    _currentRecordPath = null;
    _recordStartTime = null;
    recordingDuration.value = 0;
  }

  /// 真正开始录音（record 包，输出 m4a/aac，格式由路径扩展名决定）
  Future<void> _doStartRecording(String path) async {
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );
  }

  /// 真正停止录音（返回输出路径）
  Future<void> _doStopRecording() async {
    try {
      await _recorder.stop();
    } catch (e) {
      debugPrint('[Chat] stop 录音失败: $e');
    }
  }

  // ==================== 语音播放 ====================

  /// 点击播放/暂停语音气泡
  Future<void> togglePlay(ChatMessage msg) async {
    if (msg.type != ChatMessageType.audio) return;
    final currentId = _playingId.value;
    if (currentId == msg.id) {
      // 暂停
      await _doStopPlay();
      _playingId.value = null;
      return;
    }
    await _doStopPlay();
    _playingId.value = msg.id;
    try {
      await _doPlay(msg);
    } catch (e) {
      debugPrint('[Chat] 播放语音失败: $e');
      if (_playingId.value == msg.id) _playingId.value = null;
    }
  }

  /// 真正开始播放（just_audio）
  /// - 远程 URL 在非 Web 平台包一层 LockCachingAudioSource，保证 ExoPlayer 流式加载稳定
  /// - setUrl/setAudioSource 后显式校验 duration（null 表示源不可用）
  /// - 订阅 playEventStream + errorStream，将内部错误抛出，避免 play() 静默失败
  Future<void> _doPlay(ChatMessage msg) async {
    final src = _resolveAudioUrl(msg);
    if (src == null) {
      debugPrint('[Chat] 语音消息无可播放地址 id=${msg.id}');
      return;
    }
    debugPrint('[Chat] 开始播放 id=${msg.id} url=$src');

    await _player.stop();

    // 构造 AudioSource：非 Web 的远程 URL 走 LockCachingAudioSource
    final AudioSource source;
    final isRemote = src.startsWith('http://') || src.startsWith('https://');
    if (isRemote && !kIsWeb) {
      source = LockCachingAudioSource(
        Uri.parse(src),
        cacheFile: null, // 系统默认临时目录即可
      );
    } else {
      source = kIsWeb
          ? AudioSource.uri(Uri.parse(src))
          : isRemote
              ? AudioSource.uri(Uri.parse(src))
              : AudioSource.file(src);
    }

    StreamSubscription? errSub;
    try {
      errSub = _player.playbackEventStream
          .where((_) => false)
          .listen((_) {})
        ..onError((Object e) {
          debugPrint('[Chat] 播放过程错误 id=${msg.id}: $e');
        });

      final dur = await _player.setAudioSource(source);
      if (dur == null) {
        debugPrint('[Chat] setAudioSource 未解析到时长（音频不可用或 URL 无法访问）id=${msg.id} src=$src');
        return;
      }
      debugPrint('[Chat] 音频解析成功 id=${msg.id} duration=${dur.inMilliseconds}ms');

      _playerSub?.cancel();
      _playerSub = _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          _player.stop();
          if (_playingId.value == msg.id) _playingId.value = null;
        }
      }, onError: (Object e, StackTrace? st) {
        debugPrint('[Chat] 播放 state 错误 id=${msg.id}: $e\n$st');
        if (_playingId.value == msg.id) _playingId.value = null;
      });

      await _player.play();
    } catch (e, st) {
      debugPrint('[Chat] 播放语音异常 id=${msg.id}: $e\n$st');
      rethrow;
    } finally {
      await errSub?.cancel();
    }
  }

  Future<void> _doStopPlay() async {
    await _player.stop();
  }

  /// 解析语音消息的可播放地址：
  /// 优先 audioUrl（远程，若相对路径则拼 baseUrl）；回退 content（本地文件路径）
  String? _resolveAudioUrl(ChatMessage msg) {
    final url = msg.audioUrl;
    if (url != null && url.isNotEmpty) {
      if (url.startsWith('http://') || url.startsWith('https://')) return url;
      // 相对路径（/api/file/perm-stream/{id}）拼接后端 baseUrl
      final base = CONFIG['apiUrl']?.toString() ?? '';
      return '$base$url';
    }
    final local = msg.content;
    if (local.isNotEmpty && File(local).existsSync()) {
      return local;
    }
    return null;
  }

  // ==================== 工具方法 ====================

  String _genId() {
    return '${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(this)}';
  }

  void _appendMessage(ChatMessage msg) {
    // 避免重复
    if (messages.any((m) => m.id == msg.id)) return;
    messages.add(msg);
  }

  void _updateMessageStatus(
    String id, {
    bool? sending,
    String? error,
  }) {
    final idx = messages.indexWhere((m) => m.id == id);
    if (idx < 0) return;
    final old = messages[idx];
    messages[idx] = ChatMessage(
      id: old.id,
      content: old.content,
      type: old.type,
      sender: old.sender,
      receiver: old.receiver,
      senderName: old.senderName,
      audioUrl: old.audioUrl,
      duration: old.duration,
      timestamp: old.timestamp,
      isSelf: old.isSelf,
      sending: sending ?? old.sending,
      error: error ?? old.error,
    );
  }

  /// 上传完成后回填本地消息的 audioUrl / content（保持 sending 状态不变，等 ACK）
  void _updateMessageAudio(
    String id, {
    required String audioUrl,
    required String content,
  }) {
    final idx = messages.indexWhere((m) => m.id == id);
    if (idx < 0) return;
    final old = messages[idx];
    messages[idx] = ChatMessage(
      id: old.id,
      content: content,
      type: old.type,
      sender: old.sender,
      receiver: old.receiver,
      senderName: old.senderName,
      audioUrl: audioUrl,
      duration: old.duration,
      timestamp: old.timestamp,
      isSelf: old.isSelf,
      sending: old.sending,
      error: old.error,
    );
  }
}
