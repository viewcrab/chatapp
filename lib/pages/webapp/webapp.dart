import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:itv/utils/edit_html.dart';
import 'package:get/get.dart';

/// Webapp 页面（重构后支持 url / local 两种加载方式）
///
/// 通过 Get.arguments 传参：
///   { type: 'url' | 'local', target, appId, appName }
/// - url 类型：loadRequest 加载远程 url
/// - local 类型：loadFile 加载本地 index.html，并注入 APP.js
class Webapp extends StatefulWidget {
  const Webapp({super.key});

  @override
  State<Webapp> createState() => _WebappState();
}

class _WebappState extends State<Webapp> {
  late final WebViewController controller;
  double loadingProgress = 0;
  bool isLoading = true;
  bool isReady = false; // controller 初始化完成

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    final args = Get.arguments is Map ? Get.arguments as Map<String, dynamic> : <String, dynamic>{};
    final type = args['type']?.toString() ?? 'url';
    final target = args['target']?.toString() ?? '';

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            setState(() {
              loadingProgress = progress / 100;
              isLoading = progress < 100;
            });
          },
          onPageStarted: (String url) {
            setState(() => isLoading = true);
          },
          onPageFinished: (String url) {
            setState(() => isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('Web资源错误: ${error.description}');
          },
        ),
      )
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (JavaScriptMessage message) async {
          if (message.message == 'finish') {
            Get.back();
          }
          if (message.message == 'scan') {
            final res = await Get.toNamed('/scanner');
            if (res is String) {
              sendScanResult(res);
            }
          }
        },
      );

    if (type == 'local') {
      // 本地 index.html：注入 APP.js 后加载
      final directory = await getApplicationDocumentsDirectory();
      final appJsPath = '${directory.path}/app/APP.js';
      try {
        await EditHtml.saveDocJs(appJsPath);
        await EditHtml.injectAfterTitle(target, appJsPath);
      } catch (e) {
        debugPrint('注入 APP.js 失败: $e');
      }
      await controller.loadFile(target);
    } else {
      // 远程 url
      await controller.loadRequest(Uri.parse(target));
    }

    if (mounted) {
      setState(() => isReady = true);
    }
  }

  // 向 HTML 发送扫码结果
  void sendScanResult(String message) {
    controller.runJavaScript("actionQrCodeData('$message');");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // 顶部状态栏区域
          Container(
            color: Colors.blue,
            height: MediaQuery.of(context).padding.top,
          ),
          // 内容区
          Expanded(
            child: Stack(
              children: [
                isReady
                    ? WebViewWidget(controller: controller)
                    : const Center(child: CircularProgressIndicator()),
                if (isLoading)
                  LinearProgressIndicator(
                    value: loadingProgress,
                    backgroundColor: Colors.grey[300],
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Colors.deepPurple),
                  ),
              ],
            ),
          ),
          // 底部导航栏区域
          Container(
            color: Colors.white,
            height: MediaQuery.of(context).padding.bottom,
          ),
        ],
      ),
    );
  }
}
