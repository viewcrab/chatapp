# 微应用多实例架构（类微信小程序）

## Context

当前 webapp 模块是**单实例**：`WebappController` 一次只管一个应用，退出即销毁，无法同时打开多个、无法后台保活、无法切换。用户希望像微信小程序那样：打开多个微应用，后台 JS 状态保留，前台快速切换。

**物理约束**：webview_flutter 4.x 的 webview 必须留在 widget tree 内才能保活 JS/DOM；`WebViewController` 无公开 `dispose()` API，原生 WebView 等 GC 释放。因此 JS 状态保活范围 = **一次进入 webapp host 的会话内**（退出 host 全部销毁，下次进入是干净的）。跨会话不保留 JS 状态。

**目标产出**：`MicroAppManager`（单例）+ `MicroAppInstance`（单实例加载逻辑）+ `MicroAppHost`（Stack+Offstage 叠放多 webview）+ `MicroAppSwitcher`（多任务面板）+ `openWebapp` 顶层函数（防重复 push）。

---

## 架构总览

```
调用方 (4处) → openWebapp(appId, appName)
   │  hostMounted? → 直接 manager.open()（不重复 push）
   │  否 → Get.toNamed('/webapp', arguments)
   ▼
MicroAppHost (StatefulWidget)            MicroAppManager (GetxController + WidgetsBindingObserver, 非 permanent)
  initState: 读 arguments → manager.open   instances: RxList<MicroAppInstance>
  build: Obx → Stack[Offstage(WebViewWidget)*]  activeAppId: RxString
         active 渲染 loading/error/进度           open/switchTo/close/closeAll/_lruVictim
         firstPageLoaded 后全屏                   maxInstances: Android 6 / iOS 4
         右上角多任务按钮 → BottomSheet
   ▼
MicroAppSwitcher (BottomSheet)           MicroAppInstance (普通类, 持有 WebViewController + Rx 字段)
  渲染 instances 列表                        loadApp/_downloadAndExtract/_initWebViewLocal
  switchTo / close                          _initWebViewUrl/_openFromLocal/_ensureWebController
                                            retry/dispose/tryRecover/markActive
```

**关键设计点**：
- manager **非 permanent**，与 host 路由同生命周期。host pop → `onClose → closeAll`。`isRegistered` 守卫防止重复 put。
- 所有 instance 的 `WebViewWidget` 用 `Offstage` 叠放在 Stack，active 的 `offstage:false`，其余 `true`（保活，JS 状态完整）。
- 每个 instance 独立 `WebViewController` + 独立 JS 通道闭包（自动路由到本 instance）。
- LRU 淘汰：超过 maxInstances 时关 `lastActiveAt` 最早的非 active instance。

---

## 文件结构

**新建**：
- `lib/pages/webapp/micro_app_instance.dart` — 从 `webapp_controller.dart` 搬运加载逻辑，类改普通类，构造注入 `appId/appName/manager`，`start()` 触发 `_loadApp()`。
- `lib/pages/webapp/micro_app_manager.dart` — `GetxController` + `WidgetsBindingObserver`，管 instances/activeAppId/open/switchTo/close/LRU。
- `lib/pages/webapp/micro_app_host.dart` — `StatefulWidget`，替代 `webapp.dart`。Stack+Offstage 渲染，AppBar 全屏逻辑沿用 `firstPageLoaded`。
- `lib/pages/webapp/micro_app_switcher.dart` — `showModalBottomSheet` 多任务列表。
- `lib/pages/webapp/webapp_entry.dart` — `openWebapp(appId, appName)` 顶层函数。

**删除**：
- `lib/pages/webapp/webapp_controller.dart`（逻辑迁入 `micro_app_instance.dart`）
- `lib/pages/webapp/webapp.dart`（被 `micro_app_host.dart` 取代）

**改造**：
- `lib/routes/routes.dart` — `/webapp` 的 `page` 改 `MicroAppHost`，binding 用 `isRegistered` 守卫注册 `MicroAppManager`（非 permanent）。清理顶部 import。
- 4 处调用方改用 `openWebapp`：
  - `lib/pages/home/components/my_app_view.dart:96`
  - `lib/pages/appshop/appshop_page.dart:127` 和 `:200`
  - `lib/pages/home/components/mini_program_pull_down.dart:347`
  - `lib/pages/index_page.dart:28`（无参调试入口，**保留** `Get.toNamed('/webapp')`，host 无参时显示空态）

---

## 关键类设计

### MicroAppInstance（micro_app_instance.dart）

```dart
enum AppLoadState { checking, downloading, extracting, loadingWebView, ready, error }

class MicroAppInstance {
  MicroAppInstance({required this.appId, required this.appName, required this.manager});

  final String appId;
  final String appName;
  final MicroAppManager manager;
  final String instanceKey = UniqueKey().toString(); // Stack widget ValueKey，保持 WebViewWidget 稳定

  // Rx 字段（UI 用 Obx 监听）
  final Rx<AppLoadState> state = AppLoadState.checking.obs;
  final RxDouble progress = 0.0.obs;
  final RxString statusText = '正在检查版本...'.obs;
  final RxString errorMsg = ''.obs;
  final RxBool webReady = false.obs;
  final RxBool firstPageLoaded = false.obs;
  final RxDouble webViewProgress = 0.0.obs;
  final RxBool webLoading = true.obs;

  DateTime lastActiveAt = DateTime.now();
  WebViewController? webController;
  final AppSql db = AppSql();

  void start() => WidgetsBinding.instance.addPostFrameCallback((_) => _loadApp());
  void markActive() => lastActiveAt = DateTime.now();
  void retry() => _loadApp();

  // 照搬原 WebappController：_loadApp / _downloadAndExtract / _initWebViewLocal
  //           / _initWebViewUrl / _openFromLocal / _asMap / _setError

  Future<void> _ensureWebController() async {
    // ★ JS 通道修正：
    //   finish → manager.close(appId)  （不是 Get.back，否则连累其他 instance）
    //   scan   → Get.toNamed('/scanner')，结果用本 instance 的 webController
    //            + jsonEncode(res) 转义（原代码单引号注入漏洞）
    if (webController != null) return;
    webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) { webViewProgress.value = p/100; webLoading.value = p<100; },
        onPageStarted: (_) => webLoading.value = true,
        onPageFinished: (_) {
          webLoading.value = false;
          if (!firstPageLoaded.value) firstPageLoaded.value = true;
        },
        onWebResourceError: (e) => debugPrint('Web资源错误: ${e.description}'),
      ))
      ..addJavaScriptChannel('Flutter', onMessageReceived: (msg) async {
        if (msg.message == 'finish') {
          manager.close(appId);
        } else if (msg.message == 'scan') {
          final res = await Get.toNamed('/scanner');
          if (res is String) {
            await webController?.runJavaScript('actionQrCodeData(${jsonEncode(res)});');
          }
        }
      });
  }

  /// app 后台→前台探测恢复（保守：仅 active instance）
  Future<void> tryRecover() async {
    try {
      final url = await webController?.currentUrl();
      if (url == null || url.isEmpty) await webController?.reload();
    } catch (_) { await webController?.reload(); }
  }

  /// 释放（LRU 淘汰 / closeAll 调用）
  /// 注意：WebViewController 无公开 dispose，只能断引用等 GC
  void dispose() { webController = null; }
}
```

### MicroAppManager（micro_app_manager.dart）

```dart
class MicroAppManager extends GetxController with WidgetsBindingObserver {
  static MicroAppManager get to => Get.find();

  final RxList<MicroAppInstance> instances = <MicroAppInstance>[].obs;
  final RxString activeAppId = ''.obs;
  bool hostMounted = false;

  int get maxInstances => Platform.isIOS ? 4 : 6;  // 用户选：激进

  MicroAppInstance? get activeInstance =>
    instances.firstWhereOrNull((e) => e.appId == activeAppId.value);

  @override void onInit() { super.onInit(); WidgetsBinding.instance.addObserver(this); }
  @override void onClose() { WidgetsBinding.instance.removeObserver(this); closeAll(); super.onClose(); }
  @override void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) activeInstance?.tryRecover();
  }

  Future<void> open(String appId, String appName) async {
    final existing = instances.firstWhereOrNull((e) => e.appId == appId);
    if (existing != null) { switchTo(appId); return; }
    while (instances.length >= maxInstances) {
      final v = _lruVictim();
      if (v == null) break;
      _disposeInstance(v);
    }
    final ins = MicroAppInstance(appId: appId, appName: appName, manager: this);
    instances.add(ins);
    activeAppId.value = appId;
    ins.start();
  }

  void switchTo(String appId) {
    final ins = instances.firstWhereOrNull((e) => e.appId == appId);
    if (ins == null || ins.appId == activeAppId.value) return;
    activeInstance?.markActive();
    activeAppId.value = appId;
    ins.markActive();
  }

  void close(String appId) {
    final ins = instances.firstWhereOrNull((e) => e.appId == appId);
    if (ins == null) return;
    final wasActive = ins.appId == activeAppId.value;
    _disposeInstance(ins);
    if (wasActive) {
      final next = instances.isNotEmpty
        ? instances.reduce((a,b) => a.lastActiveAt.isAfter(b.lastActiveAt) ? a : b)
        : null;
      if (next != null) { activeAppId.value = next.appId; next.markActive(); }
      else { activeAppId.value = ''; Get.back(); }  // 一个不剩，弹出 host
    }
  }

  void closeAll() { for (final i in [...instances]) _disposeInstance(i); instances.clear(); activeAppId.value = ''; }

  void _disposeInstance(MicroAppInstance ins) { ins.dispose(); instances.remove(ins); }
  MicroAppInstance? _lruVictim() {
    final c = instances.where((e) => e.appId != activeAppId.value).toList();
    if (c.isEmpty) return null;
    c.sort((a,b) => a.lastActiveAt.compareTo(b.lastActiveAt));
    return c.first;
  }
}
```

### MicroAppHost（micro_app_host.dart）

`StatefulWidget`。`initState` 读 `Get.arguments` → `manager.open(appId, appName)`。`build` 用 `Obx`：
- `loaded = activeInstance?.firstPageLoaded.value ?? false`
- `loaded` → 全屏 `_buildFullscreen`：Stack 叠所有 instance 的 `Offstage(WebViewWidget)` + 左上角半透明返回 + 右上角半透明多任务 + active 的进度条
- 否则 → `SafeArea(_buildBody)`：AppBar（含多任务 actions 按钮）+ active 的状态占位（loading/downloading/error/ready 含进度条）。后台 instance 仍以 `Offstage(offstage:true)` 挂在 Stack 保活

**关键**：`WebViewWidget(controller: ins.webController!, key: ValueKey(ins.instanceKey))` — 同 instance 的 widget 在 Stack 重建时保持稳定。

### MicroAppSwitcher（micro_app_switcher.dart）

`showModalBottomSheet`，圆角半屏。`Obx` 渲染 `instances`（按 `lastActiveAt` 倒序）：图标（复用 `MyAppController.iconUrl`）+ 名字 + 相对时间 + 关闭叉。点击 `switchTo + Get.back`，关闭 `manager.close + 若空 Get.back`。

### openWebapp（webapp_entry.dart）

```dart
void openWebapp(String appId, String appName) {
  if (Get.isRegistered<MicroAppManager>() && Get.find<MicroAppManager>().hostMounted) {
    Get.find<MicroAppManager>().open(appId, appName);
  } else {
    Get.toNamed('/webapp', arguments: {'appId': appId, 'appName': appName});
  }
}
```

---

## 迁移步骤（每步可独立编译验证）

1. 新建 `micro_app_instance.dart`：复制 `webapp_controller.dart` 全文，类改 `MicroAppInstance`（普通类），去 `extends GetxController`/`onInit`/`Get.arguments`，改构造注入 + `start()`；JS 通道 `finish→manager.close`、`scan→jsonEncode`。**先不删原文件**。
2. 新建 `micro_app_manager.dart`：实现 `open/switchTo/close/closeAll/_disposeInstance/_lruVictim` + `WidgetsBindingObserver`。
3. 新建 `micro_app_host.dart`：`StatefulWidget`，Stack+Offstage 渲染，多任务按钮，复用原 `webapp.dart` 的 `_buildLoading/_buildDownloading/_buildError` 代码。
4. 新建 `micro_app_switcher.dart`：BottomSheet 列表。
5. 新建 `webapp_entry.dart`：`openWebapp` 函数。
6. 改 `routes.dart`：`/webapp` 的 `page` → `MicroAppHost`，binding 用 `isRegistered` 守卫注册 `MicroAppManager`（非 permanent）。
7. 改 4 处调用方 → `openWebapp(appId, appName)`（`index_page.dart` 保留无参 `Get.toNamed`）。
8. 删除 `webapp_controller.dart` 和 `webapp.dart`，清理 `routes.dart` 顶部 import。
9. 真机验证（见下）。

---

## 验证方法

**功能**：
1. 打开 zip 应用 A → 下载进度 → ready → 全屏。
2. host 内点多任务按钮 → BottomSheet 显示 A → 点 A 返回，状态保留不重载。
3. 从 home 点应用 B → `openWebapp` 判断已挂载 → 直接 `open(B)` → A 后台保活、B 前台加载。
4. B 内触发 `Flutter.postMessage('finish')` → 只关 B，A 自动切前台，host 不弹。
5. 反复打开直到超 maxInstances → 最久未活跃的被淘汰，列表正确刷新。
6. 扫码：A 触发 `scan` → 扫描页 → 结果回注 A（即使扫码期间切到 B）。
7. 后台→前台：打开 A、B 按 home 30 秒回 → 状态保留；被系统回收则 active 自动 reload。
8. 关闭最后一个 instance → host 自动 `Get.back()`。
9. home → A → home（返回）→ 再 home 点 A → 全新加载（host 已 dispose 无残留）。

**性能/内存**（重点，因选了激进上限 6/4）：
- Android Studio Profiler：连续打开 6 个 zip 应用，观察内存曲线；打开第 7 个触发淘汰后内存是否回落（若不回落是 GC 延迟，已知限制）。
- iOS Instruments：WKWebView 进程数 ≤ 4。
- 切换流畅度：6 个 instance 间快速切换，无明显白屏/卡顿。
- **若中端机出现白屏/OOM，调低 maxInstances 到 4/3**。

**边界**：断网打开 zip → `_openFromLocal` 离线回退；同一应用重复点击 → `switchTo` 不重复创建；url/zip 混用；`index_page.dart` 无参 → 不崩显示空态。

---

## 技术风险与坑

1. **WebViewController 无 dispose（最大坑）**：LRU 淘汰只能"移除 widget + 断引用"，原生 WebView 等 GC 释放。连续开关多个可能内存堆积。缓解：选了激进上限需重点真机监控；必要时 `didChangeAppLifecycleState(paused)` 主动淘汰到 ≤2 个。**不要反射调 `destroy()`**。
2. **Offstage 下 webview 仍耗资源**：后台 instance 的 JS 定时器/WebSocket/视频仍运行，耗电耗流。二期可对后台 instance 调 `runJavaScript('document.hidden=true;')` 通知页面。**本次不做**。
3. **APP.js token 时效**：`EditHtml.saveDocJs` 把 `Global().token` 写死进 APP.js。token 刷新后旧 instance 仍用旧 token。二期可 `runJavaScript('window.APP.getToken=()=>...')` 动态覆盖。**本次不做**。
4. **扫码 JS 注入**：迁移时用 `jsonEncode(res)` 修正原 `runJavaScript("actionQrCodeData('$res');")` 的单引号注入漏洞。
5. **firstPageLoaded 全屏切换抖动**：切到尚未 firstPageLoaded 的 instance 时 AppBar 闪现，可接受（微信也有类似过渡）。
6. **重复 push 防护**：必须确保所有调用方走 `openWebapp`；漏改一处会叠双 host。迁移完用 `rg "toNamed.*webapp"` 全量核对。
7. **激进上限风险**：用户选了 Android 6 / iOS 4，比推荐值激进。**必须在真机验证内存**，若 OOM 或白屏立即调低。
8. **hostMounted 竞态**：host 正在 pop 过渡时 `openWebapp` 判断可能有毫秒误差，可接受。

---

## 与现有代码的复用关系

- **加载逻辑**：原 `webapp_controller.dart` 的 `_loadApp/_downloadAndExtract/_initWebViewLocal/_initWebViewUrl/_openFromLocal/_ensureWebController/_asMap/_setError` 全部照搬到 `MicroAppInstance`，仅改 JS 通道 `finish/scan` 语义和构造注入。
- **UI 占位代码**：原 `webapp.dart` 的 `_buildLoading/_buildDownloading/_buildError` 搬到 `MicroAppHost`。
- **图标 url**：多任务面板复用 `MyAppController.iconUrl` 和 `favorites`（lib/pages/home/components/my_app_controller.dart）。
- **依赖不变**：`AppSql`/`AppNestjsApi`/`http`/`ZipUtils`/`EditHtml`/`path_provider` 均沿用。
