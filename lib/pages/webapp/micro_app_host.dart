// lib/pages/webapp/micro_app_host.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:itv/service/desktop_shortcut_service.dart';
import 'micro_app_instance.dart';
import 'micro_app_manager.dart';
import 'micro_app_switcher.dart';

/// MicroAppHost：微应用多实例宿主页面（替代原 WebappPage）
///
/// 用 Stack + Offstage 叠放所有 instance 的 WebViewWidget：
/// - active instance 的 offstage:false（可见）
/// - 其余 instance 的 offstage:true（保活，JS 状态/DOM 完整保留）
///
/// active instance 首次页面加载完成（firstPageLoaded）后永久进入全屏。
/// 右上角多任务按钮唤起 BottomSheet 切换/关闭 instance。
class MicroAppHost extends StatefulWidget {
  const MicroAppHost({super.key});

  @override
  State<MicroAppHost> createState() => _MicroAppHostState();
}

class _MicroAppHostState extends State<MicroAppHost> {
  late final MicroAppManager manager;

  @override
  void initState() {
    super.initState();
    manager = Get.find<MicroAppManager>();
    manager.hostMounted = true;

    // 读取路由 arguments，打开指定应用
    final args =
        Get.arguments is Map ? Get.arguments as Map : <String, dynamic>{};
    String appId = args['appId']?.toString() ?? '';
    String appName = args['appName']?.toString() ?? '应用';
    // 桌面快捷方式冷启动场景：Get.arguments 为空时从 service 消费 launch 参数
    if (appId.isEmpty) {
      final launch = DesktopShortcutService.instance.consumeLaunch();
      appId = launch?['appId']?.toString() ?? '';
      appName = launch?['appName']?.toString() ?? '应用';
    }
    if (appId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        manager.open(appId, appName);
      });
    }
    // 无 appId（调试入口）→ 留空，用户可点多任务按钮
  }

  @override
  void dispose() {
    manager.hostMounted = false;
    super.dispose();
  }

  void _showSwitcher() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const MicroAppSwitcher(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final active = manager.activeInstance;
      // 首次页面加载完成后永久全屏
      final bool loaded = active?.firstPageLoaded.value ?? false;
      return Scaffold(
        appBar: loaded
            ? null
            : AppBar(
                title: Text(
                  active?.appName ?? '应用',
                  style: const TextStyle(color: Colors.white),
                ),
                backgroundColor: Colors.blue,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Get.back(),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.view_carousel, color: Colors.white),
                    tooltip: '多任务',
                    onPressed: _showSwitcher,
                  ),
                ],
              ),
        body: loaded
            ? _buildFullscreen(context, active!)
            : SafeArea(child: _buildBody(active)),
      );
    });
  }

  /// 全屏：Stack 叠放所有 instance 的 WebViewWidget（Offstage 保活）
  /// + 左上角返回 + 右上角多任务 + active 的内部加载进度条
  Widget _buildFullscreen(BuildContext context, MicroAppInstance active) {
    return Stack(
      children: [
        // 所有 instance 叠放，active 可见，其余 Offstage 保活
        ...manager.instances.map((ins) => Offstage(
              offstage: ins.appId != manager.activeAppId.value,
              child: _buildInstanceView(ins),
            )),

        // 左上角半透明返回按钮
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          left: 8,
          child: _floatingButton(Icons.arrow_back, () => Get.back()),
        ),

        // 右上角半透明多任务按钮
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          right: 8,
          child: _floatingButton(Icons.view_carousel, _showSwitcher),
        ),

        // active 的内部加载进度条（webview 页面内导航时）
        if (active.webLoading.value)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              value: active.webViewProgress.value,
              backgroundColor: Colors.grey[300],
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
          ),
      ],
    );
  }

  /// 非全屏：后台 instance 保活 + active 的状态占位
  Widget _buildBody(MicroAppInstance? active) {
    return Stack(
      children: [
        // 后台 instance 保活（即便没 firstPageLoaded 也挂上 WebViewWidget）
        ...manager.instances
            .where((i) => i.appId != manager.activeAppId.value)
            .map((ins) => Offstage(offstage: true, child: _buildInstanceView(ins))),

        // active 的占位层
        if (active == null)
          const Center(child: Text('暂无应用'))
        else
          Obx(() {
            switch (active.state.value) {
              case AppLoadState.ready:
                return _buildInstanceView(active);
              case AppLoadState.downloading:
                return _buildDownloading(active);
              case AppLoadState.error:
                return _buildError(active);
              default:
                // checking / extracting / loadingWebView
                return _buildLoading(active);
            }
          }),
      ],
    );
  }

  /// 单个 instance 的 WebView（ready 后才挂；未 ready 时白底占位避免 null）
  /// Obx 监听该 instance 的 webReady/webLoading/webViewProgress
  Widget _buildInstanceView(MicroAppInstance ins) {
    return Obx(
      () => Stack(
        children: [
          if (ins.webReady.value && ins.webController != null)
            WebViewWidget(
              controller: ins.webController!,
              key: ValueKey(ins.instanceKey),
            )
          else
            const ColoredBox(color: Colors.white, child: SizedBox.expand()),
          // webview 页面内部加载进度条
          if (ins.webLoading.value && ins.webReady.value)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                value: ins.webViewProgress.value,
                backgroundColor: Colors.grey[300],
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
            ),
        ],
      ),
    );
  }

  /// 半透明悬浮圆按钮（全屏时用）
  Widget _floatingButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Colors.black38,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  // ===================== 状态占位（从原 webapp.dart 搬运）=====================

  /// 检查 / 解压 / 加载中
  Widget _buildLoading(MicroAppInstance ins) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Obx(() => Text(
                ins.statusText.value,
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              )),
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: _showSwitcher,
            icon: const Icon(Icons.view_carousel, size: 18),
            label: const Text('多任务'),
          ),
        ],
      ),
    );
  }

  /// 下载中（带百分比进度条）
  Widget _buildDownloading(MicroAppInstance ins) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() => Text(
                  ins.statusText.value,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w500),
                )),
            const SizedBox(height: 16),
            Obx(() => LinearProgressIndicator(
                  value: ins.progress.value,
                  backgroundColor: Colors.grey[300],
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Colors.blue),
                )),
          ],
        ),
      ),
    );
  }

  /// 错误页（带重试按钮）
  Widget _buildError(MicroAppInstance ins) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Obx(() => Text(
                  ins.errorMsg.value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                )),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: ins.retry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}
