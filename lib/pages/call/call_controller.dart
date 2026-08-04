import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:itv/service/webrtc_service.dart';
import 'package:itv/service/web_socket_service.dart';

/// 通话状态机
enum CallState { idle, outgoing, incoming, connected, ended }

/// 通话类型
enum CallType { video, audio }

/// 通话控制器
/// 状态流：发起方 idle→outgoing→connected→ended
///       接收方 idle→incoming→(accept)→outgoing(连接中)→connected→ended
class CallController extends GetxController {
  final WebRTCService _webrtc = WebRTCService();
  final WebSocketService _ws = Get.find<WebSocketService>();

  // 响应式状态
  final Rx<CallState> callState = CallState.idle.obs;
  final Rx<CallType> callType = CallType.video.obs;
  final RxString remoteUser = ''.obs;
  final RxString remoteName = ''.obs;
  final RxBool isMuted = false.obs;
  final RxBool isSpeakerOn = true.obs;
  final RxInt duration = 0.obs;

  // 视频渲染器（nullable：来电 incoming 状态下尚未初始化，
  // 此时 UI 不能直接访问，需先判空）
  RTCVideoRenderer? localRenderer;
  RTCVideoRenderer? remoteRenderer;
  bool _renderersReady = false;

  Timer? _timer;
  int _startTime = 0;
  Function()? _unsubscribeMessage;
  Function()? _unsubscribeEnd;

  // 接收方 PC 尚未创建时（acceptCall 中权限/渲染器/媒体获取进行中），
  // 早到的 offer / ice-candidate 需缓存，等 PC 就绪后回放，否则会因
  // _pc 为 null 被 setRemoteDescription 的 ?. 静默丢弃，导致永远不回 answer。
  bool _pcReady = false;
  Map<String, dynamic>? _pendingOffer;
  final List<Map<String, dynamic>> _pendingCandidates = [];

  @override
  void onInit() {
    super.onInit();
    _setupCallbacks();
    _subscribeSignaling();

    // 从路由参数初始化通话信息
    final args = Get.arguments as Map<String, dynamic>?;
    if (args != null) {
      remoteUser.value = (args['receiverId'] ?? args['from'] ?? '').toString();
      remoteName.value =
          (args['receiverName'] ?? args['fromName'] ?? args['from'] ?? '')
              .toString();
      callType.value =
          args['callType'] == 'audio' ? CallType.audio : CallType.video;
      final direction = args['direction'] ?? 'outgoing';
      if (direction == 'incoming') {
        callState.value = CallState.incoming;
      } else {
        // outgoing 自动发起
        startCall();
      }
    }
  }

  /// 幂等初始化渲染器（startCall/acceptCall 调用前确保已就绪）
  bool _renderersInitialized = false;
  Future<void> _ensureRenderers() async {
    if (_renderersInitialized) return;
    // 用局部变量避免 nullable 字段上 .initialize() 的空安全报错
    final local = RTCVideoRenderer();
    final remote = RTCVideoRenderer();
    await local.initialize();
    await remote.initialize();
    localRenderer = local;
    remoteRenderer = remote;
    _renderersInitialized = true;
    _renderersReady = true;
  }

  void _setupCallbacks() {
    _webrtc.onLocalStreamReady = (stream) {
      if (_renderersReady) localRenderer?.srcObject = stream;
    };
    _webrtc.onRemoteStreamReady = (stream) {
      if (_renderersReady) remoteRenderer?.srcObject = stream;
    };
    _webrtc.onIceCandidate = (candidate) {
      _ws.sendWebRTCSignal(remoteUser.value, 'ice-candidate', candidate.toMap());
    };
    _webrtc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        callState.value = CallState.connected;
        _startTime = DateTime.now().millisecondsSinceEpoch;
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          duration.value =
              (DateTime.now().millisecondsSinceEpoch - _startTime) ~/ 1000;
        });
      } else if (state ==
              RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _endCallInternal(notifyRemote: false);
      }
    };
  }

  void _subscribeSignaling() {
    _unsubscribeMessage = _ws.onWebRTCMessage((data) async {
      final type = data['type'];
      final signal = data['signal'];
      try {
        if (type == 'offer') {
          // 接收方收到 offer → setRemoteDescription + createAnswer
          // 若 PC 尚未就绪（acceptCall 异步初始化中），先缓存，待 PC 就绪后回放
          final offer = Map<String, dynamic>.from(signal);
          if (!_pcReady) {
            _pendingOffer = offer;
            debugPrint('[CALL] offer 早于 PC 就绪，已缓存');
          } else {
            await _handleOffer(offer, from: data['from'].toString());
          }
        } else if (type == 'answer') {
          await _webrtc.setRemoteDescription(Map<String, dynamic>.from(signal));
        } else if (type == 'ice-candidate') {
          final candidate = Map<String, dynamic>.from(signal);
          if (!_pcReady) {
            _pendingCandidates.add(candidate);
          } else {
            await _webrtc.addIceCandidate(candidate);
          }
        }
      } catch (e) {
        debugPrint('[CALL] 处理信令失败: $e');
      }
    });
    _unsubscribeEnd = _ws.onWebRTCEnd((_) {
      _endCallInternal(notifyRemote: false);
    });
  }

  /// 处理远端 offer：setRemoteDescription + createAnswer + setLocalDescription + 回送 answer
  Future<void> _handleOffer(Map<String, dynamic> offer,
      {required String from}) async {
    await _webrtc.setRemoteDescription(offer);
    final answer = await _webrtc.createAnswer();
    await _webrtc.setLocalDescription(answer);
    _ws.sendWebRTCSignal(from, 'answer', answer.toMap());
  }

  /// PC 就绪后回放在 PC 创建前到达的 offer / ice-candidate
  Future<void> _flushPendingSignaling() async {
    if (_pendingOffer != null) {
      final offer = _pendingOffer!;
      _pendingOffer = null;
      // 用 remoteUser 作为 from 兜底（answer 应回送给对方）
      await _handleOffer(offer, from: remoteUser.value);
    }
    if (_pendingCandidates.isNotEmpty) {
      final pending = List<Map<String, dynamic>>.from(_pendingCandidates);
      _pendingCandidates.clear();
      for (final c in pending) {
        try {
          await _webrtc.addIceCandidate(c);
        } catch (e) {
          debugPrint('[CALL] 回放缓存 candidate 失败: $e');
        }
      }
    }
  }

  /// 请求通话所需的运行时权限（麦克风必选，视频通话额外需要相机）
  /// 返回 true 表示全部已授权，false 表示被拒绝（已 toast 提示）
  Future<bool> _ensurePermissions({required bool video}) async {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      _toast('需要麦克风权限才能通话');
      return false;
    }
    if (video) {
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        _toast('需要相机权限才能进行视频通话');
        return false;
      }
    }
    return true;
  }

  // ========== 发起方 ==========
  Future<void> startCall() async {
    callState.value = CallState.outgoing;
    try {
      if (!await _ensurePermissions(video: callType.value == CallType.video)) {
        _finish();
        return;
      }
      await _ensureRenderers();
      final response = await _ws.sendWebRTCConnectRequest(
        remoteUser.value,
        callType: callType.value == CallType.video ? 'video' : 'audio',
      );
      if (response is Map && response['accepted'] == true) {
        // 对方接受 → 创建 PC + 本地流 + offer
        await _webrtc.initPeerConnection();
        final stream = await _webrtc.getLocalStream(
            video: callType.value == CallType.video);
        _webrtc.addLocalTracks(stream);
        _pcReady = true; // 发起方 PC 就绪，后续 answer / ice-candidate 可直接处理
        await _flushPendingSignaling();
        final offer = await _webrtc.createOffer();
        await _webrtc.setLocalDescription(offer);
        _ws.sendWebRTCSignal(remoteUser.value, 'offer', offer.toMap());
      } else {
        // 用服务器返回的 reason（如有）展示更精确的失败原因
        final reason = response is Map ? response['reason']?.toString() : null;
        final msg = _translateReason(reason);
        _toast(msg);
        _finish();
      }
    } catch (e) {
      _toast('呼叫失败: $e');
      _finish();
    }
  }

  // ========== 接收方 ==========
  Future<void> acceptCall() async {
    _ws.sendWebRTCConnectResponse(remoteUser.value, true);
    try {
      if (!await _ensurePermissions(video: callType.value == CallType.video)) {
        _ws.sendWebRTCConnectResponse(remoteUser.value, false,
            reason: '获取媒体失败');
        _finish();
        return;
      }
      await _ensureRenderers();
      await _webrtc.initPeerConnection();
      final stream = await _webrtc.getLocalStream(
          video: callType.value == CallType.video);
      _webrtc.addLocalTracks(stream);
      _pcReady = true; // PC 就绪，可处理 offer / ice-candidate
      callState.value = CallState.outgoing; // 切到"连接中"
      // 回放在 PC 创建前早到的 offer / ice-candidate（关键：避免 offer 被丢弃导致无 answer）
      await _flushPendingSignaling();
    } catch (e) {
      _toast('获取媒体失败: $e');
      _ws.sendWebRTCConnectResponse(remoteUser.value, false, reason: '获取媒体失败');
      _finish();
    }
  }

  void rejectCall() {
    _ws.sendWebRTCConnectResponse(remoteUser.value, false, reason: '用户拒绝');
    Get.back();
  }

  // ========== 挂断 ==========
  void endCall() {
    _endCallInternal(notifyRemote: true);
  }

  void _endCallInternal({required bool notifyRemote}) {
    if (callState.value == CallState.idle || callState.value == CallState.ended) {
      return;
    }
    final dur = duration.value;
    if (notifyRemote) {
      _ws.sendWebRTCEnd(remoteUser.value, dur);
      _sendCallRecordMessage(dur);
    }
    _timer?.cancel();
    _timer = null;
    _webrtc.close();
    _pcReady = false;
    _pendingOffer = null;
    _pendingCandidates.clear();
    if (_renderersReady) {
      localRenderer?.srcObject = null;
      remoteRenderer?.srcObject = null;
    }
    _finish();
  }

  void _finish() {
    callState.value = CallState.ended;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (Get.isRegistered<CallController>() && !(Get.isDialogOpen ?? false)) {
        Get.back();
      }
    });
  }

  void _sendCallRecordMessage(int dur) {
    final m = (dur ~/ 60).toString().padLeft(2, '0');
    final s = (dur % 60).toString().padLeft(2, '0');
    final content = callType.value == CallType.video
        ? '视频通话 $m:$s'
        : '语音通话 $m:$s';
    _ws.sendChatMessage(
      content,
      remoteUser.value,
      remoteName.value,
      messageType: 'call',
    );
  }

  // ========== 控制按钮 ==========
  Future<void> toggleMute() async {
    final muted = await _webrtc.toggleMute();
    isMuted.value = muted;
  }

  Future<void> switchCamera() async {
    await _webrtc.switchCamera();
  }

  void toggleSpeaker() {
    isSpeakerOn.value = !isSpeakerOn.value;
    // WebRTC 扬声器切换需通过底层 audio track，flutter_webrtc 暂无直接 API
    // 这里仅切换状态用于 UI（实际扬声器默认开启）
  }

  // 将 NestJS 返回的 reason 英文/枚举关键字翻译成中文提示给用户
  String _translateReason(String? reason) {
    if (reason == null || reason.isEmpty) return '对方拒绝或未接听';
    const map = {
      'Receiver not online': '对方不在线',
      'User not authenticated': '未登录或身份已失效',
      '获取媒体失败': '获取麦克风/摄像头失败',
      '用户拒绝': '对方拒绝或未接听',
    };
    return map[reason] ?? '对方拒绝或未接听';
  }

  void _toast(String msg) {
    Get.snackbar('提示', msg,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2));
  }

  @override
  void onClose() {
    _timer?.cancel();
    _unsubscribeMessage?.call();
    _unsubscribeEnd?.call();
    _webrtc.close();
    if (_renderersReady) {
      localRenderer?.dispose();
      remoteRenderer?.dispose();
    }
    super.onClose();
  }
}
