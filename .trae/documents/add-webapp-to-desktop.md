# 添加 webapp 到桌面（Android Pinned Shortcut + iOS PWA 引导）

## Context

用户希望常用应用能"添加到桌面独立打开"，像微信小程序那样从桌面图标直接进入对应 webapp，无需经过 app 首页。

移动端无法让单个 webapp 成为 OS 级独立窗口/进程（Flutter 单 Activity 限制），但 Android 支持 **Pinned Shortcut**——在桌面创建一个图标，点击启动 app 并直达指定 webapp。iOS 不允许代码动态创建桌面图标，只能引导用户在 Safari 手动"添加到主屏幕"（PWA）。

本方案实现：
- **Android**：长按常用应用 → "添加到桌面" → 调用 `ShortcutManagerCompat.requestPinShortcut` 创建桌面图标（用应用自己的图标）→ 点击桌面图标冷启动直达 `/webapp`，热启动触发 `onNewIntent` 切换
- **iOS**：长按 url 类型应用 → "添加到主屏幕" → 引导对话框 → `url_launcher` 跳 Safari（zip 类型不支持）

## 现状确认

- `MainActivity.kt`：5 行空壳 `class MainActivity : FlutterActivity()`，无重写
- `AndroidManifest.xml`：MainActivity `singleTop` + `exported=true` + 标准 MAIN/LAUNCHER，**无需任何改动**（`requestPinShortcut` 不需要额外权限）
- `applicationId=com.midea.itv`，`namespace=com.example.itv`（MainActivity 全限定名 `com.example.itv.MainActivity`，Intent 用 `Intent(this, MainActivity::class.java)` 反射拿类名，与 applicationId 无关）
- `lib/main.dart`：无 `WidgetsFlutterBinding.ensureInitialized()`（原 main 直接 runApp，需补）；`handleRouting` 路由守卫 publicRoutes=`['/login','/register']`
- `lib/pages/webapp/micro_app_host.dart`：`initState` 从 `Get.arguments` 读 `{appId, appName}` → `addPostFrameCallback` 调 `manager.open`
- `lib/pages/webapp/webapp_entry.dart`：`openWebapp(appId, appName)` 顶层入口（host 复用 vs 新 push）
- `lib/utils/toast_utils.dart`：`ToastUtils.showError/showInfo/showSuccess` 已存在
- `lib/pages/home/components/my_app_view.dart` / `mini_program_pull_down.dart`：常用应用 `GestureDetector` 只有 `onTap`，无 `onLongPress`
- pubspec **无** `url_launcher`
- `AppNestjsApi.iconUrl(iconFileId)` 拼 `${apiUrl}/api/file/perm-stream/$iconFileId`
- `http.dio` 全局可下载文件（`micro_app_instance.dart:161` 有 `http.dio.download` 用法）

## 架构概览

```
长按常用应用 → showAppLongPressMenu (BottomSheet)
   ├─ Android: "添加到桌面" → DesktopShortcutService.addToDesktop
   │    → dio 下载图标到临时文件
   │    → MethodChannel("com.itv.shortcut").invokeMethod("addToDesktop", {appId, appName, iconPath})
   │    → MainActivity.pinShortcut → ShortcutManagerCompat.requestPinShortcut
   │
   └─ iOS (url 类型): "添加到主屏幕" → 引导对话框 → url_launcher 跳 Safari

桌面图标点击:
   ├─ 冷启动: MainActivity.onCreate → 读 Intent extra "appId/appName" → 缓存 pendingLaunch
   │    → main() await DesktopShortcutService.init() → channel.invokeMethod("getLaunchAppId")
   │    → MyApp.build peekLaunch() 决定 initialRoute='/webapp'
   │    → MicroAppHost.initState consumeLaunch() → manager.open(appId, appName)
   │
   └─ 热启动: MainActivity.onNewIntent → channel.invokeMethod("onShortcutIntent", {appId, appName})
        → DesktopShortcutService 收到 → openWebapp(appId, appName) (复用 host)
```

## 文件改动清单

### 新增
- `lib/service/desktop_shortcut_service.dart` — 单例服务：MethodChannel 封装、图标下载、peek/consumeLaunch、iOS Safari 跳转
- `lib/utils/long_press_menu.dart` — `showAppLongPressMenu(context, fav)` 共用长按菜单

### 修改
- `android/app/src/main/kotlin/com/example/itv/MainActivity.kt` — 重写 `onCreate`/`onNewIntent`/`configureFlutterEngine`，注册 MethodChannel，实现 `pinShortcut` + `wrapToAdaptiveBitmap`
- `lib/main.dart` — 加 `WidgetsFlutterBinding.ensureInitialized()` + `await DesktopShortcutService.instance.init()`；`MyApp.build` 用 `peekLaunch()` 决定 `initialRoute`
- `lib/pages/webapp/micro_app_host.dart` — `initState` 增 `consumeLaunch()` 兜底（`Get.arguments` 为空时从 service 取）
- `lib/pages/home/components/my_app_view.dart` — `_buildFavoriteItem` 的 `GestureDetector` 加 `onLongPress: () => showAppLongPressMenu(context, fav)`
- `lib/pages/home/components/mini_program_pull_down.dart` — 常用应用项 `GestureDetector` 加 `onLongPress`
- `pubspec.yaml` — 加 `url_launcher: ^6.3.1`

### 不改
- `AndroidManifest.xml`（`singleTop` + `exported=true` 已满足，`requestPinShortcut` 不需权限）
- `ios/Runner/AppDelegate.swift` / `Info.plist`（iOS PWA 引导全在 Dart 侧，HTTPS scheme 不需 `LSApplicationQueriesSchemes`）

## 关键实现要点

### 1. MethodChannel 设计
- channel name：`com.itv.shortcut`
- Flutter → 原生：`getLaunchAppId()` → `Map?`；`addToDesktop({appId, appName, iconPath})` → `bool`
- 原生 → Flutter：`onShortcutIntent({appId, appName})`（`onNewIntent` 时主动推送）

### 2. Android Kotlin（MainActivity.kt）
- `onCreate`：`pendingLaunch = extractLaunchParams(intent)`
- `onNewIntent`：`setIntent(intent)` + `methodChannel?.invokeMethod("onShortcutIntent", params)`
- `configureFlutterEngine`：注册 channel + `setMethodCallHandler`
- `pinShortcut(appId, appName, iconPath)`：
  - `ShortcutInfoCompat.Builder(this, "webapp_$appId")`（稳定 id，重复添加是更新）
  - `.setShortLabel(appName)` / `.setLongLabel(appName)`
  - `.setIcon(buildIcon(iconPath))`
  - Intent：`Intent(this, MainActivity::class.java).action=ACTION_MAIN.addCategory(CATEGORY_LAUNCHER).putExtra("appId"/"appName").addFlags(SINGLE_TOP|CLEAR_TOP)`
  - `ShortcutManagerCompat.requestPinShortcut(this, shortcut, null)`（第二参 null：不需用户确认回调）
- `buildIcon(iconPath)`：
  - iconPath 非空且文件存在 → `BitmapFactory.decodeFile` → `wrapToAdaptiveBitmap` → `IconCompat.createWithAdaptiveBitmap`
  - 否则 fallback `IconCompat.createWithResource(this, R.mipmap.ic_launcher)`（用 `import com.example.itv.R` 编译期引用，避免资源缩减失效）
- `wrapToAdaptiveBitmap(src)`：把任意 bitmap 居中绘制到 108dp×108dp 画布（按 density 转 px），内容放 72dp 安全区，背景白色

### 3. DesktopShortcutService（Dart）
```dart
class DesktopShortcutService {
  static const _channel = MethodChannel('com.itv.shortcut');
  static final instance = DesktopShortcutService._();
  DesktopShortcutService._();

  Map<String, dynamic>? _pendingLaunch;
  bool _inited = false;

  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    if (!Platform.isAndroid) return; // iOS 无 channel
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShortcutIntent') {
        final a = Map<String, dynamic>.from(call.arguments as Map);
        openWebapp(a['appId']?.toString() ?? '', a['appName']?.toString() ?? '');
      }
      return null;
    });
    try {
      final r = await _channel.invokeMethod<Map>('getLaunchAppId');
      if (r != null) _pendingLaunch = Map<String, dynamic>.from(r);
    } catch (e) { debugPrint('[SHORTCUT] getLaunchAppId: $e'); }
  }

  Map<String, dynamic>? peekLaunch() => _pendingLaunch;          // MyApp.build 决定 initialRoute
  Map<String, dynamic>? consumeLaunch() {                        // MicroAppHost 取值
    final p = _pendingLaunch; _pendingLaunch = null; return p;
  }

  Future<void> addToDesktop({required String appId, required String appName,
      String? iconFileId, String? accessUrl}) async {
    if (Platform.isAndroid) {
      final iconPath = await _downloadIcon(iconFileId);          // 失败返回 ''
      try {
        final ok = await _channel.invokeMethod<bool>('addToDesktop',
            {'appId': appId, 'appName': appName, 'iconPath': iconPath});
        if (ok == true) ToastUtils.showInfo('请在弹窗中确认添加到桌面');
        else ToastUtils.showError('当前启动器不支持添加到桌面');
      } on PlatformException catch (e) { ToastUtils.showError('添加失败: ${e.message ?? e.code}'); }
    } else if (Platform.isIOS) {
      await _openInSafari(accessUrl);                            // 引导对话框 + url_launcher
    } else { ToastUtils.showInfo('当前平台不支持'); }
  }

  Future<String> _downloadIcon(String? iconFileId) async {
    if (iconFileId == null || iconFileId.isEmpty) return '';
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/shortcut_icon_$iconFileId.png');
    if (!await f.exists()) await http.dio.download(AppNestjsApi.iconUrl(iconFileId), f.path);
    return f.path;
  }
  // _openInSafari: Get.dialog 引导 → launchUrl(uri, mode: externalApplication)
}
```

### 4. main.dart 改造
- `main()` 头部加 `WidgetsFlutterBinding.ensureInitialized();`（await native 前必须）
- `await GetStorage.init();` 后加 `await DesktopShortcutService.instance.init();`
- `MyApp.build`：`final hasLaunch = DesktopShortcutService.instance.peekLaunch()?['appId']?.isNotEmpty ?? false;` → `initialRoute: hasLaunch ? '/webapp' : '/'`

### 5. MicroAppHost.initState 兜底
```dart
String appId = args['appId']?.toString() ?? '';
String appName = args['appName']?.toString() ?? '应用';
if (appId.isEmpty) {                                           // 桌面冷启动场景
  final launch = DesktopShortcutService.instance.consumeLaunch();
  appId = launch?['appId']?.toString() ?? '';
  appName = launch?['appName']?.toString() ?? '应用';
}
if (appId.isNotEmpty) {
  WidgetsBinding.instance.addPostFrameCallback((_) => manager.open(appId, appName));
}
```

### 6. 长按菜单（共用）
```dart
Future<void> showAppLongPressMenu(BuildContext ctx, Map<String, dynamic> fav) async {
  final appId = fav['app_id']?.toString() ?? '';
  final appName = fav['app_name']?.toString() ?? '';
  final iconFileId = fav['icon_file_id']?.toString();
  final accessUrl = fav['access_url']?.toString();
  final isUrlType = accessUrl != null && accessUrl.isNotEmpty;

  // iOS 且非 url 类型 → 无可添加项，直接 return
  if (Platform.isIOS && !isUrlType) return;

  await showModalBottomSheet(
    context: ctx,
    builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: Icon(Platform.isAndroid ? Icons.push_pin : Icons.add_to_home_screen),
        title: Text(Platform.isAndroid ? '添加到桌面' : '添加到主屏幕'),
        onTap: () => Navigator.pop(c, true)),
      if (Platform.isAndroid && isUrlType)
        ListTile(leading: Icon(Icons.open_in_browser), title: Text('在浏览器打开'),
          onTap: () => Navigator.pop(c, 'browser')),
      ListTile(leading: Icon(Icons.cancel), title: Text('取消'), onTap: () => Navigator.pop(c, null)),
    ])),
  ).then((action) async {
    if (action == null) return;
    await DesktopShortcutService.instance.addToDesktop(
        appId: appId, appName: appName, iconFileId: iconFileId, accessUrl: accessUrl);
    // 若 action == 'browser' 也可单独走 url_launcher（可选简化：合并到 addToDesktop）
  });
}
```

### 7. 调用点
- `my_app_view.dart` `_buildFavoriteItem` 的 `GestureDetector` 加 `onLongPress: () => showAppLongPressMenu(context, fav)`
- `mini_program_pull_down.dart` 常用应用项 `GestureDetector` 加 `onLongPress: () => showAppLongPressMenu(context, fav)`

## 迁移步骤（按序执行）

1. `pubspec.yaml` 加 `url_launcher: ^6.3.1` → `flutter pub get`
2. 新建 `lib/service/desktop_shortcut_service.dart`
3. 新建 `lib/utils/long_press_menu.dart`
4. 改造 `lib/main.dart`（加 ensureInitialized + init + peekLaunch 决定 initialRoute）
5. 改造 `lib/pages/webapp/micro_app_host.dart`（initState 加 consumeLaunch 兜底）
6. 改造 `my_app_view.dart` + `mini_program_pull_down.dart`（加 onLongPress）
7. 改造 `android/app/src/main/kotlin/com/example/itv/MainActivity.kt`（完整重写为带 channel + pinShortcut 的版本）
8. `flutter analyze` 无 error
9. 冷启动真机验证

## iOS 限制说明（需告知用户）

- iOS **无法用代码创建桌面图标**（Apple 限制）。本方案 iOS 部分是"引导式 PWA"：app 用 `url_launcher` 跳 Safari，用户在 Safari 手动点分享→"添加到主屏幕"
- 仅 **url 类型** webapp（有 `accessUrl`）可走此路径；**zip 类型**（本地包）无法 PWA，菜单不显示该项
- PWA 是否能成功"加到主屏幕"取决于 webapp 后端是否配了 PWA manifest（`manifest.json` + `apple-touch-icon`），**这部分是后端工作，不在 app 端控制范围**
- iOS 体验与 Android 不对等（Android 是 app 内一键创建，iOS 是跳浏览器手动操作）——这是平台差异，无法消除

## 验证方法

### Android
1. **冷启动直达**：长按常用应用 → 添加到桌面 → 系统确认 → 桌面出现图标 → 杀进程 → 点图标 → 直接进 `/webapp` 加载该 appId（不经过首页）
2. **热启动切换**：app 前台 → 切桌面 → 点图标 → 触发 `onNewIntent` → 复用 host `openWebapp` 切换/新建 instance
3. **图标渲染**：Pixel / 三星 / 小米真机分别测试，无变形无双 mask（若异常调 `wrapToAdaptiveBitmap` 的 safeSize 72dp 或改 `createWithBitmap`）
4. **图标下载失败**：断网或错误 iconFileId → fallback 到 `R.mipmap.ic_launcher`
5. **重复添加**：同一应用加两次 → 更新而非新建（`webapp_$appId` id 去重）
6. **adb 模拟**：`adb shell am start -n com.midea.itv/com.example.itv.MainActivity -e appId "test" -e appName "测试"` 验证 Intent extra 透传

### iOS
1. 长按 url 类型应用 → 显示"添加到主屏幕" → 引导对话框 → 跳 Safari
2. 长按 zip 类型应用 → 菜单不显示该项
3. Safari 中分享→添加到主屏幕（依赖后端 PWA manifest 配置）

### 跨平台
1. **未登录**：登出后点桌面图标 → 路由守卫拦截到 `/login`（合理）
2. **host 已挂载**：app 内已开 webapp → 点桌面图标 → 复用 host，`manager.open` 不重复 push

## 关键文件参考

- `lib/pages/webapp/webapp_entry.dart` — `openWebapp` 入口（service 直接复用）
- `lib/api/app_nestjs.api.dart:45` — `iconUrl` 拼接
- `lib/http/http.dart` — 全局 `http.dio`
- `lib/pages/webapp/micro_app_instance.dart:161` — `http.dio.download` 用法参考
- `lib/utils/toast_utils.dart` — `ToastUtils.showError/showInfo`
