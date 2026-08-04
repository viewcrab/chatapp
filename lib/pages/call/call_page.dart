import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart';
import 'call_controller.dart';

/// 通话页面：全屏视频 + 顶部信息 + 底部控制栏
/// 语音通话模式：渐变背景 + 头像 + 控制
class CallPage extends GetView<CallController> {
  const CallPage({super.key});

  @override
  Widget build(BuildContext context) {
    // 注册 Controller（路由 binding 也可以做，这里 fallback）
    if (!Get.isRegistered<CallController>()) {
      Get.put(CallController());
    }
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: SafeArea(
        child: Obx(() {
          final type = controller.callType.value;
          return type == CallType.video
              ? _buildVideoLayout()
              : _buildAudioLayout();
        }),
      ),
    );
  }

  // ==================== 视频布局 ====================

  Widget _buildVideoLayout() {
    return Stack(
      children: [
        // 远程视频全屏（renderer 为 null 时返回深色占位，不会崩溃）
        // 必须用 Obx 包裹：remoteRenderer 在 startCall/acceptCall 的
        // _ensureRenderers 中才创建，晚于页面首次 build。若不响应式重建，
        // _buildRemoteVideo 会一直停在 renderer==null 的占位 Container，
        // 即使 srcObject 已设置也看不到远端画面（音频仍能正常播放）。
        Positioned.fill(
          child: Obx(() {
            controller.callState.value; // 依赖 callState 触发重建
            return _buildRemoteVideo();
          }),
        ),
        // 来电/呼出未接通时，在视频层上方显示头像 + 名称覆盖层
        // （incoming 状态 renderer 尚未初始化，outgoing 远端流未到达）
        Positioned.fill(
          child: Obx(() {
            final s = controller.callState.value;
            if (s == CallState.incoming || s == CallState.outgoing) {
              return _buildPreCallOverlay();
            }
            return const SizedBox.shrink();
          }),
        ),
        // 顶部信息栏
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _buildTopBar(),
        ),
        // 本地小窗 PiP（仅在 connected / outgoing 显示）
        Positioned(
          top: 72,
          right: 16,
          child: Obx(() {
            final s = controller.callState.value;
            if (s != CallState.connected && s != CallState.outgoing) {
              return const SizedBox.shrink();
            }
            return _buildLocalPip();
          }),
        ),
        // 底部控制栏
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _buildBottomBar(),
        ),
      ],
    );
  }

  /// 来电/呼出时的覆盖层：深色背景 + 头像 + 名称 + 状态文案
  Widget _buildPreCallOverlay() {
    return Container(
      color: const Color(0xFF1A1A1A),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildAvatar(100),
          const SizedBox(height: 16),
          Obx(() => Text(
                controller.remoteName.value.isEmpty
                    ? '未知用户'
                    : controller.remoteName.value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                ),
              )),
          const SizedBox(height: 8),
          Obx(() {
            final s = controller.callState.value;
            final text = s == CallState.incoming
                ? (controller.callType.value == CallType.video
                    ? '邀请你视频通话'
                    : '邀请你语音通话')
                : '正在连接...';
            return Text(text,
                style: const TextStyle(color: Colors.white54, fontSize: 14));
          }),
        ],
      ),
    );
  }

  Widget _buildRemoteVideo() {
    final renderer = controller.remoteRenderer;
    // incoming 状态下 renderer 尚未初始化（null），返回深色占位
    if (renderer == null) {
      return Container(color: const Color(0xFF1A1A1A));
    }
    return RTCVideoView(
      renderer,
      mirror: false,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      placeholderBuilder: (context) => Container(color: const Color(0xFF1A1A1A)),
    );
  }

  Widget _buildLocalPip() {
    final renderer = controller.localRenderer;
    return Container(
      width: 100,
      height: 140,
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: renderer == null
          ? Container(color: Colors.black54)
          : RTCVideoView(
              renderer,
              mirror: true,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              placeholderBuilder: (context) => Container(color: Colors.black54),
            ),
    );
  }

  // ==================== 语音布局 ====================

  Widget _buildAudioLayout() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2C2C3A), Color(0xFF1A1A1A)],
        ),
      ),
      child: Column(
        children: [
          _buildTopBar(),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildAvatar(120),
                const SizedBox(height: 24),
                Obx(() => Text(
                      controller.remoteName.value.isEmpty
                          ? '未知用户'
                          : controller.remoteName.value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                      ),
                    )),
                const SizedBox(height: 12),
                Obx(() {
                  final s = controller.callState.value;
                  final text = s == CallState.incoming
                      ? '邀请你语音通话'
                      : s == CallState.outgoing
                          ? '正在连接...'
                          : s == CallState.connected
                              ? _fmtDuration(controller.duration.value)
                              : '通话已结束';
                  return Text(text,
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 14));
                }),
              ],
            ),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  // ==================== 公共组件 ====================

  Widget _buildTopBar() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Obx(() => Text(
                  controller.callType.value == CallType.video
                      ? '视频通话'
                      : '语音通话',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                )),
            const Spacer(),
            Obx(() => Text(
                  _fmtDuration(controller.duration.value),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(double size) {
    return Obx(() {
      final name = controller.remoteName.value;
      final ch = name.isEmpty ? '?' : name[0].toUpperCase();
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF5B6478), Color(0xFF2C3142)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(ch,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w300,
            )),
      );
    });
  }

  Widget _buildBottomBar() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Obx(() {
          final s = controller.callState.value;
          if (s == CallState.incoming) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionBtn(
                  icon: Icons.call_end,
                  bg: const Color(0xFFF44336),
                  onTap: controller.rejectCall,
                ),
                _buildActionBtn(
                  icon: Icons.call,
                  bg: const Color(0xFF4CAF50),
                  onTap: controller.acceptCall,
                ),
              ],
            );
          }
          // outgoing / connected / ended
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCtrlBtn(
                icon: controller.isMuted.value
                    ? Icons.mic_off
                    : Icons.mic,
                label: controller.isMuted.value ? '取消静音' : '静音',
                onTap: controller.toggleMute,
              ),
              if (controller.callType.value == CallType.video)
                _buildCtrlBtn(
                  icon: Icons.cameraswitch,
                  label: '翻转',
                  onTap: controller.switchCamera,
                ),
              _buildCtrlBtn(
                icon: controller.isSpeakerOn.value
                    ? Icons.volume_up
                    : Icons.volume_off,
                label: controller.isSpeakerOn.value ? '扬声器' : '听筒',
                onTap: controller.toggleSpeaker,
              ),
              _buildActionBtn(
                icon: Icons.call_end,
                bg: const Color(0xFFF44336),
                size: 64,
                onTap: controller.endCall,
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildCtrlBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white12,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildActionBtn({
    required IconData icon,
    required Color bg,
    double size = 56,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }

  String _fmtDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
