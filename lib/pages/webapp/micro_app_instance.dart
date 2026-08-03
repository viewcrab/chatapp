// lib/pages/webapp/micro_app_instance.dart
import 'dart:convert';
import 'package:universal_io/io.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:itv/api/app_nestjs.api.dart';
import 'package:itv/http/http.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:itv/utils/edit_html.dart';
import 'package:itv/utils/zipUtils.dart';
import 'micro_app_manager.dart';

/// 微应用加载状态
enum AppLoadState { checking, downloading, extracting, loadingWebView, ready, error }

/// MicroAppInstance：单个微应用的运行时实例（普通类，非 GetxController）
///
/// 从原 WebappController 搬运加载逻辑，去掉 GetxController 继承和 onInit，
/// 改为构造注入 appId/appName/manager + start() 触发加载。
///
/// 每个 instance 持有独立的 WebViewController（独立 JS 环境、独立导航历史）。
/// JS 通道 finish → manager.close(appId)（不再 Get.back，避免连累其他 instance）；
/// scan 结果用本 instance 自己的 webController + jsonEncode 转义回注。
class MicroAppInstance {
  MicroAppInstance({
    required this.appId,
    required this.appName,
    required this.manager,
  });

  final String appId;
  final String appName;
  final MicroAppManager manager;

  /// Stack widget 的 ValueKey，保证同 instance 的 WebViewWidget 在 Stack
  /// 重建时保持稳定（不会因列表顺序变化被销毁重建）。
  final String instanceKey = UniqueKey().toString();

  // ===== 响应式状态（UI 用 Obx 监听）=====
  final Rx<AppLoadState> state = AppLoadState.checking.obs;
  final RxDouble progress = 0.0.obs; // 下载进度 0~1
  final RxString statusText = '正在检查版本...'.obs;
  final RxString errorMsg = ''.obs;
  final RxBool webReady = false.obs;
  /// 首次页面加载完成后永久进入全屏（之后 webview 内部导航不再回到带 AppBar 的状态）
  final RxBool firstPageLoaded = false.obs;

  // ===== WebView =====
  WebViewController? webController;
  final RxDouble webViewProgress = 0.0.obs; // webview 页面内部加载进度
  final RxBool webLoading = true.obs;

  /// LRU 依据：最后活跃时间
  DateTime lastActiveAt = DateTime.now();

  final AppSql db = AppSql();

  /// 由 manager 在创建后调用（替代原 onInit 的 _loadApp 触发）
  void start() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadApp();
    });
  }

  void markActive() => lastActiveAt = DateTime.now();

  void retry() => _loadApp();

  /// 主流程：版本检查 → 下载/解压 → 打开
  Future<void> _loadApp() async {
    state.value = AppLoadState.checking;
    statusText.value = '正在检查版本...';
    errorMsg.value = '';

    try {
      // 1. 查本地记录
      final localFav = await db.getFavoriteByAppId(appId);
      if (localFav == null) {
        _setError('应用未添加到常用');
        return;
      }
      final localVersion = localFav['version']?.toString();
      final appCode = localFav['app_code']?.toString() ?? appId;
      final cachedAccessUrl = localFav['access_url']?.toString();
      final localPath = localFav['local_path']?.toString();

      // 2. 拉远程详情（失败则回退本地）
      Map<String, dynamic> latest;
      try {
        final detail = await AppNestjsApi.getAppDetail(appId);
        latest = _asMap(detail['latestVersion']);
      } catch (e) {
        debugPrint('[MICRO_APP] 拉取远程详情失败，回退本地/缓存: $e');
        await _openFromLocal(appCode, localPath, cachedAccessUrl);
        return;
      }

      if (latest.isEmpty) {
        _setError('该应用暂无可用版本');
        return;
      }

      final remoteVersion = latest['version']?.toString() ?? '';
      final accessUrl = latest['accessUrl']?.toString();
      final packageFileId = latest['packageFileId']?.toString();

      if (accessUrl != null && accessUrl.isNotEmpty) {
        // ===== url 类型：把最新地址写回 DB，然后加载 =====
        if (localVersion != remoteVersion) {
          await db.updateFavoriteVersion(appId, remoteVersion,
              accessUrl: accessUrl);
          debugPrint('[MICRO_APP] url 类型：已更新最新地址到 DB');
        }
        await _initWebViewUrl(accessUrl);
      } else if (packageFileId != null && packageFileId.isNotEmpty) {
        // ===== zip 类型：本地已是最新直接打开，否则下载解压 =====
        final docsDir = await getApplicationDocumentsDirectory();
        final targetPath = '${docsDir.path}/app/$appCode';
        final indexFile = File('$targetPath/index.html');

        if (localVersion == remoteVersion && await indexFile.exists()) {
          debugPrint('[MICRO_APP] zip 类型：本地已是最新版本，直接打开');
          await _initWebViewLocal(indexFile);
        } else {
          await _downloadAndExtract(
            packageFileId: packageFileId,
            appCode: appCode,
            remoteVersion: remoteVersion,
            targetPath: targetPath,
            indexFile: indexFile,
          );
        }
      } else {
        _setError('该版本未配置访问地址或包文件');
      }
    } catch (e, st) {
      debugPrint('[MICRO_APP] _loadApp 失败: $e');
      debugPrint('[MICRO_APP] 堆栈: $st');
      _setError('打开失败: $e');
    }
  }

  /// 下载并解压 zip 包，回写 DB 版本号
  Future<void> _downloadAndExtract({
    required String packageFileId,
    required String appCode,
    required String remoteVersion,
    required String targetPath,
    required File indexFile,
  }) async {
    final zipUrl = AppNestjsApi.packageUrl(packageFileId);
    final tempDir = await getTemporaryDirectory();
    final zipFile = File('${tempDir.path}/${appCode}_$remoteVersion.zip');

    // 1. 下载（带进度）
    state.value = AppLoadState.downloading;
    statusText.value = '正在下载更新 0%';
    progress.value = 0.0;
    await http.dio.download(zipUrl, zipFile.path,
        onReceiveProgress: (count, total) {
      if (total > 0) {
        progress.value = count / total;
        statusText.value = '正在下载更新 ${(count / total * 100).toInt()}%';
      }
    });

    // 2. 解压（先清旧目录）
    state.value = AppLoadState.extracting;
    statusText.value = '正在解压...';
    final extractDir = Directory(targetPath);
    if (await extractDir.exists()) {
      await extractDir.delete(recursive: true);
    }
    await extractDir.create(recursive: true);
    await ZipUtils.extractZipFile(zipFile, targetDirectory: targetPath);
    await zipFile.delete(); // 清理临时 zip

    // 3. 回写 DB 版本号 + 本地路径
    await db.updateFavoriteVersion(
      appId,
      remoteVersion,
      packageFileId: packageFileId,
      localPath: targetPath,
    );
    debugPrint('[MICRO_APP] zip 类型：已更新 DB 版本号=$remoteVersion');

    // 4. 校验 index.html 并打开
    if (await indexFile.exists()) {
      await _initWebViewLocal(indexFile);
    } else {
      _setError('应用包内未找到 index.html');
    }
  }

  /// 网络失败时回退：优先本地 zip 包，其次缓存 url
  Future<void> _openFromLocal(
      String appCode, String? localPath, String? cachedAccessUrl) async {
    if (localPath != null && localPath.isNotEmpty) {
      final indexFile = File('$localPath/index.html');
      if (await indexFile.exists()) {
        debugPrint('[MICRO_APP] 离线回退：用本地 zip 包打开');
        statusText.value = '离线模式：使用本地包';
        await _initWebViewLocal(indexFile);
        return;
      }
    }
    if (cachedAccessUrl != null && cachedAccessUrl.isNotEmpty) {
      debugPrint('[MICRO_APP] 离线回退：用缓存 url 打开');
      statusText.value = '离线模式：使用缓存地址';
      await _initWebViewUrl(cachedAccessUrl);
      return;
    }
    _setError('网络不可用且本地无缓存包');
  }

  // ===================== WebView 初始化 =====================

  /// 初始化 WebViewController（JS 通道、导航代理）
  Future<void> _ensureWebController() async {
    if (webController != null) return;
    webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int p) {
            webViewProgress.value = p / 100;
            webLoading.value = p < 100;
          },
          onPageStarted: (_) => webLoading.value = true,
          onPageFinished: (_) {
            webLoading.value = false;
            // 首次页面加载完成 → 永久进入全屏
            if (!firstPageLoaded.value) firstPageLoaded.value = true;
          },
          onWebResourceError: (e) =>
              debugPrint('Web资源错误: ${e.description}'),
        ),
      )
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (JavaScriptMessage message) async {
          if (message.message == 'finish') {
            // ★ 关闭本 instance（不是 Get.back，否则连累其他 instance）
            manager.close(appId);
          } else if (message.message == 'scan') {
            final res = await Get.toNamed('/scanner');
            if (res is String) {
              // ★ 用本 instance 自己的 controller 回注 + jsonEncode 转义
              await webController?.runJavaScript(
                  'actionQrCodeData(${jsonEncode(res)});');
            }
          }
        },
      );
  }

  /// 加载本地 index.html（注入 APP.js）
  Future<void> _initWebViewLocal(File indexFile) async {
    state.value = AppLoadState.loadingWebView;
    statusText.value = '正在加载...';
    await _ensureWebController();
    final directory = await getApplicationDocumentsDirectory();
    final appJsPath = '${directory.path}/app/APP.js';
    try {
      await EditHtml.saveDocJs(appJsPath);
      await EditHtml.injectAfterTitle(indexFile.path, appJsPath);
    } catch (e) {
      debugPrint('[MICRO_APP] 注入 APP.js 失败: $e');
    }
    await webController!.loadFile(indexFile.path);
    state.value = AppLoadState.ready;
    webReady.value = true;
  }

  /// 加载远程 url
  Future<void> _initWebViewUrl(String url) async {
    state.value = AppLoadState.loadingWebView;
    statusText.value = '正在加载...';
    await _ensureWebController();
    await webController!.loadRequest(Uri.parse(url));
    state.value = AppLoadState.ready;
    webReady.value = true;
  }

  // ===================== 恢复 / 释放 =====================

  /// app 后台→前台探测恢复（保守：仅 active instance 由 manager 调用）
  Future<void> tryRecover() async {
    try {
      final url = await webController?.currentUrl();
      if (url == null || url.isEmpty) {
        await webController?.reload();
      }
    } catch (_) {
      await webController?.reload();
    }
  }

  /// 释放（LRU 淘汰 / closeAll 调用）
  /// 注意：WebViewController 无公开 dispose，只能断引用等 GC
  void dispose() {
    webController = null;
  }

  // ===================== 工具 =====================

  void _setError(String msg) {
    errorMsg.value = msg;
    state.value = AppLoadState.error;
    debugPrint('[MICRO_APP] 错误: $msg');
  }

  Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return v.cast<String, dynamic>();
    return <String, dynamic>{};
  }
}
