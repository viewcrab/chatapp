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

  /// 返回键处理（优先级）：
  /// 1. active webview 内部还能后退（有网页历史）→ webview.goBack()，不退出
  /// 2. 已在网页最首页 → 切到上一个 instance（返回上一个小程序）
  /// 3. 没有上一个 instance → 退出 host
  Future<void> _back() async {
    final active = manager.activeInstance;
    if (active != null && active.webController != null) {
      try {
        if (await active.webController!.canGoBack()) {
          await active.webController!.goBack();
          return; // 网页内部后退，不退出
        }
      } catch (e) {
        debugPrint('webview canGoBack 失败: $e');
      }
    }
    // 已在网页最首页 → 切上一个 instance / 退出 host
    if (!manager.back()) Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _back();
      },
      child: Obx(() {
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
                automaticallyImplyLeading: false,
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildCapsule(Colors.white24),
                  ),
                ],
              ),
        body: loaded
            ? _buildFullscreen(context, active!)
            : SafeArea(child: _buildBody(active)),
      );
      }),
    );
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

        // 右上角胶囊按钮：左=多任务(运行的小程序)，右=关闭(返回/退出)
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          right: 8,
          child: _buildCapsule(Colors.black38),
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

  /// 微信风格胶囊按钮：左=多任务(运行的小程序)，右=关闭(返回/退出)
  /// [bg] 全屏用 Colors.black38，AppBar 上用 Colors.white24
  Widget _buildCapsule(Color bg) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _capsuleBtn(Icons.view_carousel, _showSwitcher),
          Container(width: 1, height: 16, color: Colors.white38),
          _capsuleBtn(Icons.close, _back),
        ],
      ),
    );
  }

  Widget _capsuleBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Icon(icon, color: Colors.white, size: 16),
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
