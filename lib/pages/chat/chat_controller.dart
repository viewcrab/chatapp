import 'dart:async';
import 'package:universal_io/io.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ScrollController, WidgetsBinding, Curves;
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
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
  late final String peerUserId;
  late final String peerUserName;
  late final String peerUserCode; // 仅用于日志展示，不参与消息收发

  // ==================== 当前登录用户 ====================
  // 统一使用用户 id 作为 sender / receiver
  String get myUserId => authController.userInfo?.id ?? '';
  String get myUserName => authController.name ?? authController.nickName ?? '';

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

    // 从路由 arguments 读取对方信息
    final args = Get.arguments as Map<String, dynamic>? ?? {};
    peerUserId = args['userId']?.toString() ?? '';
    peerUserName = args['userName']?.toString() ?? '用户';
    peerUserCode = args['userCode']?.toString() ?? '';

    debugPrint('[Chat] 与 $peerUserName 建立对话 userCode=$peerUserCode');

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
    // 释放滚动控制器
    scrollController.dispose();
    super.onClose();
  }

  // ==================== WebSocket 监听 ====================

  void _bindWebSocketListener() {
    _wsListenerUnsub = webSocketService.onMessage((dynamic data) {
      try {
        if (data == null || data is! Map) return;
        final map = Map<String, dynamic>.from(data as Map);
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
  void _handleSendSuccess(Map<String, dynamic> map) {
    final sender = map['sender']?.toString() ?? '';
    final receiver = map['receiver']?.toString() ?? '';
    final content = map['content']?.toString() ?? '';
    final newId = map['id']?.toString();
    // sender/receiver 统一用 id 匹配
    final isPeerMsg = (sender == myUserId && receiver == peerUserId);
    if (!isPeerMsg) return;

    // 找到同一条（sender+receiver+content+sending=true），替换 id 并清除 sending
    final idx = messages.lastIndexWhere((m) =>
        m.sending &&
        m.isSelf &&
        m.sender == myUserId &&
        m.receiver == peerUserId &&
        m.content == content);
    if (idx < 0) return;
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
  }

  /// 处理对方发来的聊天消息；如果是我自己发的消息 echo（socket.io 广播回来），直接丢弃
  void _handleIncomingChat(Map<String, dynamic> map) {
    final sender = map['sender']?.toString() ?? map['from']?.toString() ?? '';
    final receiver = map['receiver']?.toString() ?? map['to']?.toString() ?? '';

    // 只处理"对方发给我"或"我发给对方"的消息（sender/receiver 用 id 匹配）
    final isPeerMsg = (sender == peerUserId && receiver == myUserId) ||
        (sender == myUserId && receiver == peerUserId);
    if (!isPeerMsg) return;

    // 如果是自己发的消息的 echo（通常由 CHAT_MESSAGE_SUCCESS 来确认），直接跳过，不要重复渲染
    if (sender == myUserId) {
      final newId = map['id']?.toString() ?? '';
      if (newId.isNotEmpty && messages.any((m) => m.id == newId)) return;
      // 否则 fallback：CHAT_MESSAGE_SUCCESS 可能没收到，补一个"成功确认"
      _handleSendSuccess(map);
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
    }
  }

  // ==================== 历史记录 ====================

  /// 带重试的历史记录拉取（参考 PC 端 fetchChatHistoryWithRetry）
  Future<Map<String, dynamic>?> _fetchChatHistoryWithRetry({
    required int retryCount,
  }) async {
    try {
      print('$myUserId $peerUserId');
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
    if (peerUserId.isEmpty || myUserId.isEmpty) {
      debugPrint('[Chat] userId 缺失，跳过拉取历史');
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
      print(res);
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
    if (peerUserId.isEmpty) {
      Get.snackbar('提示', '对方 userId 为空，无法发送');
      return;
    }

    final msg = ChatMessage(
      id: _genId(),
      content: text,
      type: ChatMessageType.text,
      sender: myUserId,
      receiver: peerUserId,
      senderName: myUserName,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      isSelf: true,
      sending: true,
    );
    _appendMessage(msg);
    // 发送消息后滚动到底部
    shouldScrollToBottom.value = true;

    try {
      // receiver 用对方用户 id
      webSocketService.sendChatMessage(text, peerUserId, peerUserName);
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
    if (peerUserId.isEmpty) return false;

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

  /// 停止录音并发送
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

    final msg = ChatMessage(
      id: _genId(),
      content: path,
      type: ChatMessageType.audio,
      sender: myUserId,
      receiver: peerUserId,
      senderName: myUserName,
      duration: duration,
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      isSelf: true,
      sending: true,
    );
    _appendMessage(msg);

    try {
      // 发送：content 为本地路径（真实项目中应先上传得到 URL 再发送，然后传入 audioUrl）
      // 用 sendChatMessage 统一封装，receiver 用对方用户 id
      webSocketService.sendChatMessage(
        path,
        peerUserId,
        peerUserName,
        messageType: 'audio',
        duration: duration,
      );
      // 等服务端 CHAT_MESSAGE_SUCCESS 再置为发送成功，这里不提前置位
    } catch (e) {
      debugPrint('[Chat] 语音发送失败: $e');
      _updateMessageStatus(msg.id, sending: false, error: '$e');
    } finally {
      _cleanupRecording();
    }
  }

  /// 取消录音（滑出按钮范围）
  Future<void> cancelRecording() async {
    if (!isRecording.value) return;
    await _doStopRecording();
    _recordTimer?.cancel();
    _recordTimer = null;
    isRecording.value = false;
    _cleanupRecording();
  }

  void _cleanupRecording() {
    // 删除临时文件（可选：保留用于回放）
    final p = _currentRecordPath;
    if (p != null && File(p).existsSync()) {
      try {
        // File(p).deleteSync();
      } catch (_) {}
    }
    _currentRecordPath = null;
    _recordStartTime = null;
    recordingDuration.value = 0;
  }

  /// 真正开始录音（预留接入 record 包）
  Future<void> _doStartRecording(String path) async {
    // TODO: 引入 record 包后，改为实际录音
    // 这里写入空文件占位，确保路径存在
    await File(path).create(recursive: true);
  }

  /// 真正停止录音
  Future<void> _doStopRecording() async {
    // TODO: 引入 record 包后，改为实际停止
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

  /// 预留：真正开始播放（接入 just_audio 或 audioplayers 后替换实现）
  Future<void> _doPlay(ChatMessage msg) async {
    // TODO: 接入 just_audio / audioplayers 播放
    // 这里用 Timer 模拟播放完毕回调
    final sec = (msg.duration ?? 1).clamp(1, 60);
    await Future.delayed(Duration(seconds: sec));
    if (_playingId.value == msg.id) {
      _playingId.value = null;
    }
  }

  Future<void> _doStopPlay() async {
    // TODO: 停止真实播放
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
}
