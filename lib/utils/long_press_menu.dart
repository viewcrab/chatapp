// lib/utils/long_press_menu.dart
import 'package:universal_io/io.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:itv/service/desktop_shortcut_service.dart';
import 'package:itv/utils/toast_utils.dart';

/// 常用应用长按菜单（Android: 添加到桌面 / 在浏览器打开；iOS: 添加到主屏幕）
///
/// 在 my_app_view / mini_program_pull_down 的常用应用项 GestureDetector.onLongPress 调用。
Future<void> showAppLongPressMenu(
  BuildContext context,
  Map<String, dynamic> fav,
) async {
  final appId = fav['app_id']?.toString() ?? '';
  final appName = fav['app_name']?.toString() ?? '';
  final iconFileId = fav['icon_file_id']?.toString();
  final accessUrl = fav['access_url']?.toString();
  final isUrlType = accessUrl != null && accessUrl.isNotEmpty;

  // iOS 且非 url 类型 → 无可添加项，直接 return
  if (Platform.isIOS && !isUrlType) return;

  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Platform.isAndroid
                ? Icons.push_pin
                : Icons.add_to_home_screen),
            title: Text(Platform.isAndroid ? '添加到桌面' : '添加到主屏幕'),
            onTap: () => Navigator.pop(c, 'primary'),
          ),
          if (Platform.isAndroid && isUrlType)
            ListTile(
              leading: const Icon(Icons.open_in_browser),
              title: const Text('在浏览器打开'),
              onTap: () => Navigator.pop(c, 'browser'),
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.cancel),
            title: const Text('取消'),
            onTap: () => Navigator.pop(c, null),
          ),
        ],
      ),
    ),
  );

  if (action == null) return;

  if (action == 'browser') {
    // 直接用外部浏览器打开 URL（不创建桌面快捷方式）
    final uri = Uri.parse(accessUrl!);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ToastUtils.showError('无法打开链接');
    }
    return;
  }

  // 'primary'：Android 创建桌面快捷方式 / iOS 引导跳 Safari
  await DesktopShortcutService.instance.addToDesktop(
    appId: appId,
    appName: appName,
    iconFileId: iconFileId,
    accessUrl: accessUrl,
  );
}
