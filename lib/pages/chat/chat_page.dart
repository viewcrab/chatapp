import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'chat_controller.dart';
import 'user_detail_page.dart';
import 'group_info_page.dart';

/// 聊天页面
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late ChatController controller;
  final TextEditingController _textCtrl = TextEditingController();
  // 输入模式：false=文本输入框，true=按住说话按钮
  bool _isVoiceMode = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ChatController());
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          controller.isGroup ? controller.groupName : controller.peerUserName,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        backgroundColor: Colors.blue,
        elevation: 4,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Get.back(),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        actions: [
          IconButton(
            onPressed: () {
              if (controller.isGroup) {
                Get.to(() => GroupInfoPage(
                      groupId: controller.groupId,
                      groupName: controller.groupName,
                    ));
              } else {
                Get.to(() => UserDetailPage(
                      userId: controller.peerUserId,
                      userName: controller.peerUserName,
                    ));
              }
            },
            icon: const Icon(Icons.more_horiz, color: Colors.white, size: 24),
            tooltip: '查看更多',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // 消息列表
          Expanded(child: _buildMessageList()),
          // 输入栏
          _buildInputBar(context),
        ],
      ),
    );
  }

  // ==================== 消息列表 ====================

  Widget _buildMessageList() {
    return Obx(() {
      final list = controller.messages;
      return NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // 参考PC端：scrollTop < 50 触发加载（不必完全滚到顶，体验更流畅）
          if (notification is ScrollUpdateNotification ||
              notification is OverscrollNotification) {
            final metrics = notification.metrics;
            if (metrics.extentBefore < 50 &&
                !controller.isLoadingHistory.value &&
                controller.hasMoreHistory.value) {
              controller.loadHistory();
            }
          }
          return false;
        },
        child: list.isEmpty
            ? _buildEmpty()
            : ListView.builder(
                // 绑定 controller 管理的 ScrollController
                controller: controller.scrollController,
                reverse: false,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: list.length + 1,
                itemBuilder: (ctx, idx) {
                  // 第一个位置放"加载历史"的指示器
                  if (idx == 0) {
                    return _buildLoadingHeader();
                  }
                  final msg = list[idx - 1];
                  return _buildMessageBubble(msg);
                },
              ),
      );
    });
  }

  Widget _buildEmpty() {
    return Center(
      child: Obx(() {
        // 加载失败：显示重试按钮
        if (controller.loadError.value) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, color: Colors.grey, size: 40),
              const SizedBox(height: 8),
              const Text('加载失败', style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => controller.loadHistory(),
                child: const Text('重试'),
              ),
            ],
          );
        }
        if (controller.isLoadingHistory.value) {
          return const CircularProgressIndicator();
        }
        return const Text('暂无消息，发送一条吧',
            style: TextStyle(color: Colors.grey));
      }),
    );
  }

  Widget _buildLoadingHeader() {
    return Obx(() {
      // 加载失败：顶部显示重试
      if (controller.loadError.value) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: GestureDetector(
              onTap: () => controller.loadHistory(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.refresh, color: Colors.blue, size: 14),
                  SizedBox(width: 4),
                  Text('加载失败，点击重试',
                      style: TextStyle(color: Colors.blue, fontSize: 12)),
                ],
              ),
            ),
          ),
        );
      }
      if (!controller.isLoadingHistory.value) return const SizedBox.shrink();
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: Text('加载中...', style: TextStyle(color: Colors.grey))),
      );
    });
  }

  // ==================== 单条消息气泡 ====================

  Widget _buildMessageBubble(ChatMessage msg) {
    final isSelf = msg.isSelf;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isSelf ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isSelf) _buildAvatar(msg, left: true),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Get.width * 0.7,
              minWidth: 40,
            ),
            child: Column(
              crossAxisAlignment:
                  isSelf ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                // 群聊时：非自己发的消息在气泡上方显示发送者昵称
                if (controller.isGroup && !isSelf)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 2),
                    child: Text(
                      msg.senderName.isNotEmpty ? msg.senderName : '成员',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                _buildBubbleContent(msg, isSelf),
                _buildBubbleFooter(msg),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isSelf) _buildAvatar(msg, left: false),
        ],
      ),
    );
  }

  Widget _buildAvatar(ChatMessage msg, {required bool left}) {
    final name = msg.senderName;
    final ch = name.isEmpty ? '?' : name[0];
    return CircleAvatar(
      radius: 18,
      backgroundColor: left ? Colors.blue.shade100 : Colors.orange.shade100,
      child: Text(ch,
          style: TextStyle(
              color: left ? Colors.blue : Colors.orange, fontSize: 16)),
    );
  }

  Widget _buildBubbleContent(ChatMessage msg, bool isSelf) {
    final bg = isSelf ? Colors.blue : Colors.white;
    final fg = isSelf ? Colors.white : Colors.black87;
    final box = BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: box,
      child: msg.type == ChatMessageType.audio
          ? _buildAudioBubble(msg, isSelf, fg)
          : Text(msg.content, style: TextStyle(color: fg, fontSize: 15)),
    );
  }

  Widget _buildAudioBubble(ChatMessage msg, bool isSelf, Color fg) {
    return AudioBubble(
      msg: msg,
      fg: fg,
      controller: controller,
    );
  }

  Widget _buildBubbleFooter(ChatMessage msg) {
    final items = <Widget>[];
    if (msg.sending) {
      items.add(const SizedBox(
          width: 10,
          height: 10,
          child: CircularProgressIndicator(strokeWidth: 1.5)));
      items.add(const SizedBox(width: 4));
      items.add(const Text('发送中', style: TextStyle(color: Colors.grey, fontSize: 11)));
    } else if (msg.error != null) {
      items.add(const Icon(Icons.error_outline, color: Colors.red, size: 12));
      items.add(const SizedBox(width: 4));
      items.add(Expanded(
          child: Text('发送失败: ${msg.error}',
              style: const TextStyle(color: Colors.red, fontSize: 11))));
    }
    items.add(const SizedBox(width: 4));
    items.add(Text(_formatTime(msg.timestamp),
        style: const TextStyle(color: Colors.grey, fontSize: 11)));

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: items,
      ),
    );
  }

  // ==================== 输入栏 ====================

  /// 新布局（微信风格）：
  ///   [ 文本框 / 按住说话 ]  [ 语音/键盘切换 ]  [ + 号 ]
  /// - +号在右边（点击弹出视频/语音通话菜单）
  /// - 右边只放一个切换输入框和语音的按钮（无发送按钮，文本走键盘"发送"键提交）
  Widget _buildInputBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // 切换按钮：语音模式 → 显示键盘图标；文本模式 → 显示语音图标
            _buildSwitchButton(),
            const SizedBox(width: 8),
            // 中间：文本框 或 按住说话
            Expanded(
              child: _isVoiceMode ? _buildHoldToTalk() : _buildTextField(),
            ),
            
            const SizedBox(width: 8),
            // +号（最右）：点击弹出视频/语音通话菜单
            GestureDetector(
              onTap: _showCallMenu,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_circle, color: Colors.blue, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 文本输入框
  /// 高度与“按住说话”框一致（单行 40），多行时增长到 100
  Widget _buildTextField() {
    return Container(
      constraints: const BoxConstraints(minHeight: 40, maxHeight: 100),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: TextField(
        controller: _textCtrl,
        maxLines: 5,
        minLines: 1,
        style: const TextStyle(fontSize: 15, height: 1.4),
        textInputAction: TextInputAction.send,
        onSubmitted: (val) {
          if (val.trim().isNotEmpty) {
            controller.sendText(val);
            _textCtrl.clear();
          }
        },
        decoration: const InputDecoration(
          hintText: '请输入消息...',
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    );
  }

  /// 按住说话按钮（语音模式下显示）
  Widget _buildHoldToTalk() {
    return GestureDetector(
      onLongPressStart: (_) => controller.startRecording(),
      onLongPressEnd: (_) => controller.stopRecordingAndSend(),
      onLongPressCancel: () => controller.cancelRecording(),
      child: Obx(() {
        final recording = controller.isRecording.value;
        return Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: recording ? Colors.red.shade100 : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(20),
          ),
          child: recording
              ? Text(
                  '松开发送 · ${controller.recordingDuration.value}"',
                  style: TextStyle(color: Colors.red.shade700, fontSize: 14),
                )
              : const Text('按住说话',
                  style: TextStyle(color: Colors.black54, fontSize: 14)),
        );
      }),
    );
  }

  /// 语音/键盘切换按钮
  Widget _buildSwitchButton() {
    return GestureDetector(
      onTap: () => setState(() => _isVoiceMode = !_isVoiceMode),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          shape: BoxShape.circle,
        ),
        child: Icon(
          _isVoiceMode ? Icons.keyboard : Icons.mic,
          color: Colors.blue,
          size: 20,
        ),
      ),
    );
  }

  // ==================== 通话菜单 ====================

  /// + 号点击：弹出底部菜单选「视频通话 / 语音通话」
  void _showCallMenu() {
    Get.bottomSheet(
      Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.videocam, color: Colors.blue, size: 28),
                title: const Text('视频通话'),
                onTap: () {
                  Get.back();
                  _startCall('video');
                },
              ),
              ListTile(
                leading: const Icon(Icons.phone, color: Colors.green, size: 28),
                title: const Text('语音通话'),
                onTap: () {
                  Get.back();
                  _startCall('audio');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
    );
  }

  void _startCall(String callType) {
    final userId = controller.peerUserId;
    final userName = controller.peerUserName;
    if (userId.isEmpty) {
      Get.snackbar('提示', '请先选择聊天对象',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    Get.toNamed('/call', arguments: {
      'receiverId': userId,
      'receiverName': userName,
      'callType': callType,
      'direction': 'outgoing',
    });
  }

  // ==================== 时间格式化 ====================

  String _formatTime(int timestamp) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final sameDay = dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (sameDay) return '$hh:$mm';
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day;
    if (isYesterday) return '昨天 $hh:$mm';
    return '${dt.month}/${dt.day} $hh:$mm';
  }
}

/// 语音消息气泡：点击播放/暂停，播放中显示跳动均衡器动效
class AudioBubble extends StatefulWidget {
  final ChatMessage msg;
  final Color fg;
  final ChatController controller;

  const AudioBubble({
    super.key,
    required this.msg,
    required this.fg,
    required this.controller,
  });

  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _syncAnim(bool playing) {
    if (playing && !_anim.isAnimating) {
      _anim.repeat(reverse: true);
    } else if (!playing && _anim.isAnimating) {
      _anim.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final playing = widget.controller.playingId == widget.msg.id;
      _syncAnim(playing);
      final dur = (widget.msg.duration ?? 1).clamp(1, 60);
      final barWidth = 60.0 + (dur * 2.0).clamp(0, 120);
      return InkWell(
        onTap: () => widget.controller.togglePlay(widget.msg),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              playing ? Icons.pause : Icons.play_arrow,
              color: widget.fg,
              size: 20,
            ),
            const SizedBox(width: 6),
            // 播放中显示均衡器动效；否则显示静态长度条
            playing
                ? _Equalizer(animation: _anim, color: widget.fg)
                : Container(
                    width: barWidth,
                    height: 3,
                    decoration: BoxDecoration(
                      color: widget.fg.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
            const SizedBox(width: 8),
            Text('$dur"',
                style: TextStyle(color: widget.fg, fontSize: 12)),
          ],
        ),
      );
    });
  }
}

/// 三根跳动竖条（播放指示）
class _Equalizer extends AnimatedWidget {
  final Color color;
  const _Equalizer({required Animation<double> animation, required this.color})
      : super(listenable: animation);

  Animation<double> get _progress => listenable as Animation<double>;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _bar(0.3, 0.7),
          _bar(0.6, 1.0),
          _bar(0.2, 0.5),
        ],
      ),
    );
  }

  Widget _bar(double low, double high) {
    // 0→1 周期里用正弦近似得到 0..1 的起伏，再映射到 [low, high]
    final t = (_progress.value * math.pi).abs();
    final v = (0.5 + 0.5 * math.sin(t * 2)).clamp(0.0, 1.0);
    final h = (low + (high - low) * v) * 16;
    return Container(
      width: 3,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1.5),
      ),
    );
  }
}
