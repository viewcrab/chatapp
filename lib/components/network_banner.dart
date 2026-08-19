import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/service/network_service.dart';

/// 网络断开重连提示横幅
/// 显示在应用顶部，类似微信的网络提示
class NetworkBanner extends StatelessWidget {
  const NetworkBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final NetworkService networkService = Get.find<NetworkService>();

    return Obx(() {
      // 网络正常不显示
      if (!networkService.showReconnectBanner.value) {
        return const SizedBox.shrink();
      }

      return GestureDetector(
        onTap: networkService.manualReconnect,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: networkService.isReconnecting.value 
                ? Colors.blue.shade600 
                : Colors.orange.shade600,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              networkService.isReconnecting.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(
                      Icons.wifi_off,
                      color: Colors.white,
                      size: 18,
                    ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  networkService.isReconnecting.value
                      ? '正在重新连接...'
                      : '网络连接已断开，点击重新连接',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!networkService.isReconnecting.value)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '重试',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

/// 重连中加载指示器（用于聊天页面等子页面）
class ReconnectingIndicator extends StatelessWidget {
  const ReconnectingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final NetworkService networkService = Get.find<NetworkService>();

    return Obx(() {
      if (!networkService.isReconnecting.value) {
        return const SizedBox.shrink();
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        color: Colors.blue.shade50,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '正在重新连接...',
              style: TextStyle(
                color: Colors.blue.shade700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    });
  }
}