# Webapp 页面重构方案（GetX Controller/View 模式）

## Context（背景）

当前「打开应用」的逻辑全部写在 [my_app_controller.dart](file:///g:/project/flutter-app/lib/pages/home/components/my_app_controller.dart) 的 `openApp` 方法里：拉远程详情 → 判断 url/zip → 下载/解压 → 更新 DB → 跳转 `/webapp` 并把算好的 `type`/`target` 通过 `Get.arguments` 传过去。`webapp.dart` 只负责渲染。

问题：
- 下载/版本检查逻辑耦合在列表 controller 里，职责不清；
- 「我的应用」点击后要先在 controller 跑完一整套异步流程才跳页，loading 状态散落在 `loadingAppIds`；
- `webapp.dart` 是纯 `StatefulWidget`，与应用其它页面的 GetX 模式不一致。

目标：把「版本检查 + 下载 + 解压 + DB 更新 + 渲染」整体迁入 webapp 页面，用 `WebappController` + `WebappPage(GetView)` 重构。「我的应用」/「全部应用」点击应用后**直接跳 `/webapp`**，只传 `appId`，由 webapp 自己判断本地包并按需下载。

## 架构

```
MyAppView / AppshopPage  ──Get.toNamed('/webapp', {appId, appName})──▶  /webapp
                                                                          │
                                                ┌─────────────────────────┤
                                                │   WebappController      │
                                                │   (route binding 注册)   │
                                                │   - 版本检查             │
                                                │   - 下载/解压            │
                                                │   - DB 版本回写          │
                                                │   - 持有 WebViewController│
                                                └────────┬────────────────┘
                                                         │
                                                ┌────────▼─────────┐
                                                │ WebappPage        │
                                                │ (GetView<WebappController>)│
                                                │ - loading/进度/错误 │
                                                │ - WebViewWidget    │
                                                └──────────────────┘
```

**职责分离：**
- `MyAppController`：只管常用应用列表（add/remove/load），删除 `openApp` 与 `loadingAppIds`
- `WebappController`：单个应用的「打开」全流程（检查/下载/解压/渲染）

## WebappController 设计

### 响应式状态
```dart
enum AppLoadState { checking, downloading, extracting, loadingWebView, ready, error }

final Rx<AppLoadState> state = AppLoadState.checking.obs;
final RxDouble progress = 0.0.obs;       // 下载进度 0~1
final RxString statusText = '正在检查版本...'.obs;
final RxString errorMsg = ''.obs;
WebViewController? webController;         // 非 Rx，普通字段
final RxBool webReady = false.obs;
```

### onInit 流程（版本检查 → 下载 → 打开）
1. 从 `Get.arguments` 取 `{ appId, appName }`（**只传这两个，type/target 由 controller 自己算**）
2. `db.getFavoriteByAppId(appId)` → 拿本地记录（`app_code`、`version`、`local_path`、`access_url`、`package_file_id`）
   - 若返回 null（未添加到常用）→ `state=error`「应用未添加到常用」
3. `AppNestjsApi.getAppDetail(appId)` → 取 `latestVersion`（`version` / `accessUrl` / `packageFileId`）
   - 若 `latestVersion` 为空 → `state=error`「该应用暂无可用版本」
   - **网络失败时回退**：catch 后若本地有可用包（index.html 存在 或 accessUrl 缓存非空）→ 用本地/缓存打开，否则报错
4. 分支判断（与现 `openApp` 一致，仅迁移位置）：
   - **url 类型**（`accessUrl` 非空）：
     - 若 `remoteVersion != localVersion` → `db.updateFavoriteVersion(appId, remoteVersion, accessUrl: accessUrl)`（**把最新地址写回 DB**）
     - `_initWebViewUrl(accessUrl)` → `state=ready`
   - **zip 类型**（`packageFileId` 非空）：
     - `localPath = ${docs.path}/app/$appCode`，`indexFile = $localPath/index.html`
     - 若 `localVersion == remoteVersion` 且 `indexFile` 存在 → 直接 `_initWebViewLocal(indexFile)`
     - 否则 → `_downloadAndExtract(...)`：
       - `state=downloading`，`http.dio.download(packageUrl, tempZip, onReceiveProgress)` 更新 `progress`
       - 清空旧 `localPath` 目录 → `ZipUtils.extractZipFile(zipFile, targetDirectory: localPath)` → `state=extracting`
       - `db.updateFavoriteVersion(appId, remoteVersion, packageFileId: packageFileId, localPath: localPath)`（**回写版本号+路径**）
       - 删临时 zip
       - 校验 `indexFile` 存在 → `_initWebViewLocal(indexFile)`
   - 都没有 → `state=error`「该版本未配置访问地址或包文件」

### WebView 初始化（复用现有逻辑）
- `_initWebViewLocal(indexFile)`：`EditHtml.saveDocJs(APP.js)` → `EditHtml.injectAfterTitle(indexFile, appJsPath)` → `webController.loadFile(indexFile)` → `webReady=true`
- `_initWebViewUrl(url)`：`webController.loadRequest(Uri.parse(url))` → `webReady=true`
- JS Channel `Flutter`：`finish`→`Get.back()`；`scan`→`Get.toNamed('/scanner')` 回传（保留现 webapp.dart:60-72 逻辑）
- NavigationDelegate：`onProgress` 更新进度、`onPageFinished` 隐藏进度条

> 用 `WidgetsBinding.instance.addPostFrameCallback` 包裹 `_loadApp()`，避免 onInit 中改 Rx 触发「setState during build」。

## WebappPage 设计（GetView）

```dart
class WebappPage extends GetView<WebappController> {
  const WebappPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(controller.appName), backgroundColor: Colors.blue),
      body: Obx(() {
        switch (controller.state.value) {
          case AppLoadState.ready: return WebViewWidget(controller.webController!);
          case AppLoadState.downloading: return _downloadView();   // 进度条+百分比
          case AppLoadState.error: return _errorView();            // 错误文案+重试
          default: return _loadingView();                          // checking/extracting/loadingWebView
        }
      }),
    );
  }
}
```
- 下载中：`LinearProgressIndicator(value: progress)` + `statusText`（「正在下载更新 45%」）
- 错误：`errorMsg` + 「重试」按钮调用 `controller.retry()`
- ready 但 webview 内部加载中：底部细进度条（保留现 `isLoading/loadingProgress`）

## 文件改动清单

| 文件 | 改动 |
|------|------|
| `lib/pages/webapp/webapp_controller.dart` | **新建**：`WebappController extends GetxController`，承载上述全部流程 |
| `lib/pages/webapp/webapp.dart` | **重写**：`WebappPage extends GetView<WebappController>`，按 state 渲染 loading/进度/错误/webview |
| `lib/routes/routes.dart` | `/webpage` 路由加 `binding: BindingsBuilder(() => Get.put(WebappController()))`（非 permanent，退出即 dispose） |
| `lib/pages/home/components/my_app_view.dart` | 常用项 `onTap` 改为 `Get.toNamed('/webapp', arguments: {'appId': appId, 'appName': appName})`；删除 `loading`/`loadingAppIds` 相关代码 |
| `lib/pages/appshop/appshop_page.dart` | `_buildFavoriteItem.onTap` 同上直接跳 webapp；`_buildAllAppItem`：已添加→跳 webapp，未添加→`addToFavorites`；删除 loading 代码 |
| `lib/pages/home/components/my_app_controller.dart` | **删除 `openApp` 方法与 `loadingAppIds` 字段**；保留 favorites/allApps/add/remove/load/isFavorite/iconUrl |

## 复用的现有工具（不重写）
- [ZipUtils.extractZipFile](file:///g:/project/flutter-app/lib/utils/zipUtils.dart#L31) — 解压
- [EditHtml.saveDocJs / injectAfterTitle](file:///g:/project/flutter-app/lib/utils/edit_html.dart#L46) — 注入 APP.js
- [http.dio.download](file:///g:/project/flutter-app/lib/http/http.dart) — 下载（带 `onReceiveProgress`）
- [AppNestjsApi.getAppDetail / packageUrl](file:///g:/project/flutter-app/lib/api/app_nestjs.api.dart) — 远程详情/下载 url
- [AppSql.getFavoriteByAppId / updateFavoriteVersion](file:///g:/project/flutter-app/lib/sql/app_sql.dart) — 本地版本读写

## 关键设计决策
1. **只传 appId + appName**：webapp 自己查 DB（appCode/localPath）和远程（latestVersion），不再让调用方算 type/target，解耦。
2. **每次打开都联网检查版本**（符合「判断是否最新，不是就下载」）；**无网络时回退本地包**，保证离线可用。
3. **url 类型也回写 DB**：`updateFavoriteVersion(accessUrl)` 把最新地址写回，满足「远程地址要把最新地址放上去」。
4. **WebappController 非 permanent**：每次打开应用是全新实例，退出 webapp 即 dispose，避免状态残留。
5. **删除 MyAppController.openApp**：职责彻底分离，列表 controller 不再管「打开」。

## 验证方法
1. 冷启动 `flutter run`，进入「我的应用」
2. 点击常用应用 → 进入 webapp，观察：先显示「正在检查版本...」→（若需更新）「正在下载更新 X%」→「正在解压...」→ 显示 webview
3. 再次点击同一应用（本地已是最新）→ 应直接进入，跳过下载
4. 在 NestJS 管理端给该应用发布新版本 → app 端再次打开 → 应触发下载更新，DB `version` 字段更新为新版本号
5. url 类型应用：修改后端 accessUrl → app 端打开 → 应加载新地址，DB `access_url` 更新
6. 断网后打开本地已有应用 → 应回退本地包正常打开
7. 打开未添加版本的应用 → 显示「该应用暂无可用版本」错误页
