import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/service/web_socket_service.dart';
import 'package:itv/controllers/auth_controller.dart';

/// 网络状态服务
/// 监听网络变化，提供重连提示控制
class NetworkService extends GetxService {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  // 网络是否可用
  final RxBool isConnected = true.obs;
  // 是否显示重连提示
  final RxBool showReconnectBanner = false.obs;
  // 是否正在重连中
  final RxBool isReconnecting = false.obs;
  // 重连尝试次数
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 3;

  final WebSocketService _wsService = Get.find<WebSocketService>();
  final AuthController _authController = Get.find<AuthController>();

  // 重连回调
  VoidCallback? onReconnect;

  @override
  void onInit() {
    super.onInit();
    _initConnectivity();
    _subscription = _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }

  /// 初始化网络状态
  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _updateConnectionStatus(result);
    } catch (e) {
      debugPrint('网络状态检查失败: $e');
    }
  }

  /// 更新网络状态
  void _updateConnectionStatus(List<ConnectivityResult> results) {
    final isConnectedNow = results.isNotEmpty && results.first != ConnectivityResult.none;

    // 如果网络从断开变为连接
    if (!isConnected.value && isConnectedNow) {
      debugPrint('网络已恢复，自动重连...');
      _autoReconnect();
    }

    // 如果网络从连接变为断开
    if (isConnected.value && !isConnectedNow) {
      debugPrint('网络已断开');
      showReconnectBanner.value = true;
    }

    isConnected.value = isConnectedNow;
  }

  /// 自动重连
  Future<void> _autoReconnect() async {
    if (isReconnecting.value) return;
    isReconnecting.value = true;
    _reconnectAttempts = 0;

    try {
      final success = await _doReconnect();

      if (success) {
        // 隐藏重连提示
        showReconnectBanner.value = false;
        Get.snackbar(
          '提示',
          '网络已恢复，已重新连接',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        // 重连失败，保持提示框显示
        showReconnectBanner.value = true;
        Get.snackbar(
          '提示',
          '网络已恢复，但重连失败，请点击重试',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      debugPrint('自动重连失败: $e');
      showReconnectBanner.value = true;
    } finally {
      isReconnecting.value = false;
    }
  }

  /// 执行重连逻辑，返回是否成功
  Future<bool> _doReconnect() async {
    // 1. 重连 WebSocket
    if (!_wsService.isConnected.value) {
      _wsService.connect();
      // 等待连接建立
      await Future.delayed(const Duration(seconds: 2));
    }

    // 检查 WebSocket 是否真正连接成功
    int retries = 0;
    while (!_wsService.isConnected.value && retries < 5) {
      await Future.delayed(const Duration(milliseconds: 500));
      retries++;
    }

    if (!_wsService.isConnected.value) {
      debugPrint('WebSocket 连接失败');
      return false;
    }

    // 2. 如果已登录，重新发送用户信息
    if (_authController.isLoggedIn) {
      _wsService.sendCurrentUserInfo();
      // 等待用户信息注册完成
      await Future.delayed(const Duration(milliseconds: 500));
    }

    // 3. 执行自定义重连回调（如刷新消息列表）
    try {
      onReconnect?.call();
    } catch (e) {
      debugPrint('重连回调执行失败: $e');
      // 回调失败不算重连失败，只是数据刷新失败
    }

    return true;
  }

  /// 手动重连（用户点击横幅触发）
  Future<void> manualReconnect() async {
    if (isReconnecting.value) return;
    
    // 显示重连中状态，但保留提示框
    isReconnecting.value = true;
    _reconnectAttempts = 0;

    try {
      bool success = false;
      
      // 尝试重连，最多重试 _maxReconnectAttempts 次
      while (!success && _reconnectAttempts < _maxReconnectAttempts) {
        _reconnectAttempts++;
        debugPrint('手动重连尝试 ${_reconnectAttempts}/$_maxReconnectAttempts');
        
        // 重新连接 WebSocket
        _wsService.close();
        _wsService.connect();
        
        // 等待连接建立
        await Future.delayed(const Duration(seconds: 2));

        // 检查 WebSocket 是否真正连接成功
        int retries = 0;
        while (!_wsService.isConnected.value && retries < 5) {
          await Future.delayed(const Duration(milliseconds: 500));
          retries++;
        }

        if (_wsService.isConnected.value) {
          // 如果已登录，重新发送用户信息
          if (_authController.isLoggedIn) {
            _wsService.sendCurrentUserInfo();
            await Future.delayed(const Duration(milliseconds: 500));
          }

          // 执行重连回调
          try {
            onReconnect?.call();
          } catch (e) {
            debugPrint('重连回调执行失败: $e');
          }

          success = true;
          break;
        } else {
          debugPrint('第 $_reconnectAttempts 次重连失败');
          // 如果不是最后一次，等待后重试
          if (_reconnectAttempts < _maxReconnectAttempts) {
            await Future.delayed(const Duration(seconds: 2));
          }
        }
      }

      if (success) {
        // ✅ 重连成功：隐藏提示框
        showReconnectBanner.value = false;
        Get.snackbar(
          '提示',
          '已重新连接成功',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        // ❌ 重连失败：保持提示框显示
        showReconnectBanner.value = true;
        Get.snackbar(
          '错误',
          '重连失败，请检查网络后重试',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      debugPrint('手动重连异常: $e');
      // ❌ 异常：保持提示框显示
      showReconnectBanner.value = true;
      Get.snackbar(
        '错误',
        '重连异常: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isReconnecting.value = false;
    }
  }

  /// 关闭重连提示（用户手动关闭）
  void dismissBanner() {
    showReconnectBanner.value = false;
  }
}