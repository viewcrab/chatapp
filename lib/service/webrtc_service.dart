import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter/foundation.dart';

/// WebRTC 配置：ICE 服务器（生产环境需配置 coturn TURN 服务器）
final Map<String, dynamic> _iceServers = {
  'iceServers': <Map<String, dynamic>>[
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ],
};

final Map<String, dynamic> _rtcConfig = {
  'iceServers': _iceServers['iceServers'],
  'iceTransportPolicy': 'all',
  'sdpSemantics': 'unified-plan',
};

/// WebRTC 服务封装
/// 处理 RTCPeerConnection 的创建、本地媒体流获取、信令交换和通话控制
class WebRTCService {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  bool _micMuted = false;

  // 回调
  void Function(MediaStream)? onLocalStreamReady;
  void Function(MediaStream)? onRemoteStreamReady;
  void Function(RTCIceCandidate)? onIceCandidate;
  void Function(RTCPeerConnectionState)? onConnectionState;

  /// 初始化 PeerConnection
  Future<void> initPeerConnection() async {
    await close();
    _pc = await createPeerConnection(_rtcConfig, <String, dynamic>{
      'mandatory': <String, dynamic>{},
      'optional': <Map<String, dynamic>>[
        {'DtlsSrtpKeyAgreement': true},
      ],
    });

    _pc!.onIceCandidate = (candidate) {
      onIceCandidate?.call(candidate);
    };
    _pc!.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        onRemoteStreamReady?.call(event.streams.first);
      } else {
        // 对方客户端只发 track 未发 stream：
        // MediaStream 是抽象类无法直接构造，依赖上层 track 也无法独立渲染视频，
        // 这里只记录日志。现代 WebRTC 客户端（浏览器/Flutter）都会带 streams。
        debugPrint('[WebRTC] 收到 track 但无 stream，kind=${event.track.kind}');
      }
    };
    _pc!.onConnectionState = (state) {
      onConnectionState?.call(state);
    };
  }

  /// 获取本地媒体流（视频/语音）
  Future<MediaStream> getLocalStream({required bool video}) async {
    final stream = await navigator.mediaDevices.getUserMedia(
      <String, dynamic>{
        'audio': true,
        'video': video
            ? <String, dynamic>{
                'facingMode': 'user',
                'width': 1280,
                'height': 720,
              }
            : false,
      },
    );
    _localStream = stream;
    onLocalStreamReady?.call(stream);
    return stream;
  }

  /// 添加本地 tracks 到 PeerConnection
  void addLocalTracks(MediaStream stream) {
    if (_pc == null) return;
    for (final track in stream.getTracks()) {
      _pc!.addTrack(track, stream);
    }
  }

  /// 创建 Offer
  Future<RTCSessionDescription> createOffer() async {
    if (_pc == null) throw Exception('PeerConnection 未初始化');
    return _pc!.createOffer(<String, dynamic>{
      'mandatory': <String, dynamic>{
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': true,
      },
      'optional': <Map<String, dynamic>>[],
    });
  }

  /// 创建 Answer
  Future<RTCSessionDescription> createAnswer() async {
    if (_pc == null) throw Exception('PeerConnection 未初始化');
    return _pc!.createAnswer(<String, dynamic>{
      'mandatory': <String, dynamic>{
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': true,
      },
      'optional': <Map<String, dynamic>>[],
    });
  }

  Future<void> setLocalDescription(RTCSessionDescription desc) async {
    await _pc?.setLocalDescription(desc);
  }

  Future<void> setRemoteDescription(Map<String, dynamic> desc) async {
    await _pc?.setRemoteDescription(
      RTCSessionDescription(desc['sdp']?.toString(), desc['type']?.toString()),
    );
  }

  /// 添加远端 ICE 候选
  Future<void> addIceCandidate(Map<String, dynamic> candidate) async {
    if (_pc == null) {
      debugPrint('[WebRTC] addIceCandidate: PC 未初始化');
      return;
    }
    final idx = candidate['sdpMLineIndex'];
    await _pc!.addCandidate(RTCIceCandidate(
      candidate['candidate']?.toString(),
      candidate['sdpMid']?.toString(),
      idx is int ? idx : int.tryParse(idx?.toString() ?? ''),
    ));
  }

  /// 静音/取消静音麦克风
  Future<bool> toggleMute() async {
    _micMuted = !_micMuted;
    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        track.enabled = !_micMuted;
      }
    }
    return _micMuted;
  }

  /// 切换前后摄像头
  Future<void> switchCamera() async {
    if (_localStream == null) return;
    final videoTracks = _localStream!.getVideoTracks();
    if (videoTracks.isEmpty) return;
    await videoTracks.first.switchCamera();
  }

  /// 关闭并释放资源
  Future<void> close() async {
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        track.stop();
      }
      _localStream = null;
    }
    if (_pc != null) {
      try {
        await _pc!.close();
      } catch (e) {
        debugPrint('[WebRTC] close PC error: $e');
      }
      _pc = null;
    }
    _micMuted = false;
  }
}
