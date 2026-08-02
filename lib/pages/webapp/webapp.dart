// lib/pages/webapp/webapp.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'webapp_controller.dart';

/// WebappPage：应用打开页面（GetX GetView 模式）
///
/// 由 MyAppView / AppshopPage 跳转，arguments 只需传 { appId, appName }。
/// 版本检查 / 下载 / 解压 / DB 回写 / WebView 加载全部在 WebappController 内完成。
/// 页面根据 controller.state 渲染：loading / 下载进度 / 错误重试 / WebView。
class WebappPage extends GetView<WebappController> {
  const WebappPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // 首次页面加载完成后永久全屏（之后 webview 内部导航不再回到带 AppBar 的状态）
      final bool loaded = controller.firstPageLoaded.value;
      return Scaffold(
        appBar: loaded
            ? null
            : AppBar(
                title: Text(
                  controller.appName,
                  style: const TextStyle(color: Colors.white),
                ),
                backgroundColor: Colors.blue,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Get.back(),
                ),
              ),
        body: loaded ? _buildFullscreen(context) : SafeArea(child: _buildBody()),
      );
    });
  }

  /// 全屏 WebView（加载成功后），左上角保留半透明返回按钮
  Widget _buildFullscreen(BuildContext context) {
    return Stack(
      children: [
        WebViewWidget(controller: controller.webController!),
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          left: 8,
          child: GestureDetector(
            onTap: () => Get.back(),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Colors.black38,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    return Obx(() {
      switch (controller.state.value) {
        case AppLoadState.ready:
          return _buildWebView();
        case AppLoadState.downloading:
          return _buildDownloading();
        case AppLoadState.error:
          return _buildError();
        default:
          // checking / extracting / loadingWebView
          return _buildLoading();
      }
    });
  }

  /// WebView 就绪后的内容（含页面内部加载进度条）
  Widget _buildWebView() {
    return Stack(
      children: [
        WebViewWidget(controller: controller.webController!),
        if (controller.webLoading.value)
          LinearProgressIndicator(
            value: controller.webViewProgress.value,
            backgroundColor: Colors.grey[300],
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
          ),
      ],
    );
  }

  /// 检查 / 解压 / 加载中
  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Obx(() => Text(
                controller.statusText.value,
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              )),
        ],
      ),
    );
  }

  /// 下载中（带百分比进度条）
  Widget _buildDownloading() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() => Text(
                  controller.statusText.value,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w500),
                )),
            const SizedBox(height: 16),
            Obx(() => LinearProgressIndicator(
                  value: controller.progress.value,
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
  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Obx(() => Text(
                  controller.errorMsg.value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                )),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: controller.retry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}
