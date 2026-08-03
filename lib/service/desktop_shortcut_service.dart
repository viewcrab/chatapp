// lib/service/desktop_shortcut_service.dart
import 'package:universal_io/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:itv/api/app_nestjs.api.dart';
import 'package:itv/http/http.dart';
import 'package:itv/pages/webapp/webapp_entry.dart';
import 'package:itv/utils/toast_utils.dart';

/// 桌面快捷方式服务（Android Pinned Shortcut + iOS PWA 引导）
///
/// Android：
/// - 长按常用应用 → addToDesktop → MethodChannel → ShortcutManagerCompat.requestPinShortcut
/// - 桌面图标点击冷启动 → MainActivity.onCreate 读 Intent extra → main() init() 拿到 → peekLaunch 决定 initialRoute
/// - 桌面图标点击热启动 → MainActivity.onNewIntent → channel 主动推送 onShortcutIntent → openWebapp
///
/// iOS：
/// - 无原生 channel，addToDesktop 走 _openInSafari 引导用户用 Safari「添加到主屏幕」（仅 url 类型）
class DesktopShortcutService {
  static const _channel = MethodChannel('com.itv.shortcut');
  static final DesktopShortcutService instance = DesktopShortcutService._();
  DesktopShortcutService._();

  Map<String, dynamic>? _pendingLaunch;
  bool _inited = false;

  /// main() 中 await：拿冷启动 launch 参数 + 注册热启动监听
  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    if (!Platform.isAndroid) return; // iOS 无原生 channel
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShortcutIntent') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        _openWebappFromShortcut(
          args['appId']?.toString() ?? '',
          args['appName']?.toString() ?? '',
        );
      }
      return null;
    });
    try {
      final result = await _channel.invokeMethod<Map>('getLaunchAppId');
      if (result != null) _pendingLaunch = Map<String, dynamic>.from(result);
    } catch (e) {
      debugPrint('[SHORTCUT] getLaunchAppId 失败: $e');
    }
  }

  /// MyApp.build 时只读，决定 initialRoute
  Map<String, dynamic>? peekLaunch() => _pendingLaunch;

  /// MicroAppHost.initState 消费，拿后清空
  Map<String, dynamic>? consumeLaunch() {
    final p = _pendingLaunch;
    _pendingLaunch = null;
    return p;
  }

  void _openWebappFromShortcut(String appId, String appName) {
    if (appId.isEmpty) return;
    openWebapp(appId, appName);
  }

  /// 长按菜单触发的主入口
  Future<void> addToDesktop({
    required String appId,
    required String appName,
    String? iconFileId,
    String? accessUrl,
  }) async {
    if (Platform.isAndroid) {
      await _addToDesktopAndroid(appId, appName, iconFileId);
    } else if (Platform.isIOS) {
      await _openInSafari(accessUrl);
    } else {
      ToastUtils.showInfo('当前平台不支持添加到桌面');
    }
  }

  Future<void> _addToDesktopAndroid(
      String appId, String appName, String? iconFileId) async {
    String iconPath = '';
    try {
      iconPath = await _downloadIcon(iconFileId);
    } catch (e) {
      debugPrint('[SHORTCUT] 图标下载失败，将用 fallback: $e');
    }
    try {
      final ok = await _channel.invokeMethod<bool>('addToDesktop', {
        'appId': appId,
        'appName': appName,
        'iconPath': iconPath,
      });
      if (ok == true) {
        ToastUtils.showInfo('请在弹窗中确认添加到桌面');
      } else {
        ToastUtils.showError('当前启动器不支持添加到桌面');
      }
    } on PlatformException catch (e) {
      ToastUtils.showError('添加到桌面失败: ${e.message ?? e.code}');
    }
  }

  /// 下载图标到临时目录（已存在则复用），返回绝对路径；失败返回空串
  Future<String> _downloadIcon(String? iconFileId) async {
    if (iconFileId == null || iconFileId.isEmpty) return '';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/shortcut_icon_$iconFileId.png');
    if (!await file.exists()) {
      await http.dio.download(AppNestjsApi.iconUrl(iconFileId), file.path);
    }
    return file.path;
  }

  /// iOS：引导对话框 → url_launcher 跳 Safari（用户在 Safari 手动「添加到主屏幕」）
  Future<void> _openInSafari(String? accessUrl) async {
    if (accessUrl == null || accessUrl.isEmpty) {
      ToastUtils.showError('该应用不支持在 Safari 打开');
      return;
    }
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('添加到主屏幕'),
        content: const Text(
          '即将在 Safari 中打开此应用。\n\n'
          '请在 Safari 中点击底部分享按钮，选择「添加到主屏幕」。',
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Get.back(result: true),
              child: const Text('去 Safari')),
        ],
      ),
    );
    if (confirmed != true) return;
    final uri = Uri.parse(accessUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ToastUtils.showError('无法打开链接');
    }
  }
}
