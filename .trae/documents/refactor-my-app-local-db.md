# 重构 MyAppView / MyAppController — 本地数据库 + 常用/全部应用 + 版本检查下载

## Context（背景与目标）

当前 `my_app_view` / `my_app_controller` / `appshop_page` / `webapp` 基于旧 lmes 后端 `AppApi`（`FILE_BODY` base64 zip，无 url 字段），数据结构与最近完成的 NestJS「应用管理模块」不匹配。

本次重构将 Flutter 端 MyApp 体系切换到 NestJS 应用管理模块（`app` + `app_version` 表），实现：
- **常用 app**（用户手动添加，存本地数据库）与 **全部应用**（NestJS 实时拉取）在同一页面上下分区
- 全部应用每个右上角加号/减号图标，点加号添加到常用、减号从常用移除
- 添加到常用时**不下载**，首次点击打开时才检查版本并下载/打开
- 点击常用 app 进入 webapp：
  - **url 类型**（`accessUrl` 有值）：版本不同则 loading 后重新加载 url，更新本地版本号
  - **zip 类型**（`packageFileId` 有值）：版本不同则 loading → 下载 zip → 按 `appCode` 解压到本地沙箱 → webview 加载 `index.html` → 更新本地版本号

## 数据来源与字段映射

NestJS 应用管理模块（已存在，见 `nestjs-api/src/modules/app/`）：

| NestJS 字段 | 用途 |
|---|---|
| `app.id` / `app.appCode` / `app.appName` / `app.appType` / `app.iconFileId` | 应用基础信息 |
| `app.latestVersion.version` | 版本号（用于版本对比） |
| `app.latestVersion.accessUrl` | url 类型访问地址 |
| `app.latestVersion.packageFileId` | zip 类型包文件 id（引用 file_record） |

- 列表：`GET /api/app/query?page=1&pageSize=100` → `{ list: [...{latestVersion}], total }`
- 详情：`GET /api/app/detail/:id` → `{ ...app, latestVersion }`
- 图标 url：`${baseUrl}/api/file/perm-stream/${iconFileId}`（`perm-stream` 不校验 JWT，可直接 `Image.network`）
- zip 下载：`${baseUrl}/api/file/perm-stream/${packageFileId}`（dio 下载为 zip 文件）

> 鉴权：NestJS 用 JWT `Authorization: Bearer`；Flutter `http.dart` 现在只发 `x-access-token`。新增的 NestJS API 调用需在 `Options(headers: {'Authorization': 'Bearer ${authController.token}'})` 单独补 header（不改动全局拦截器，避免影响 lmes 请求）。

## 实施步骤

### 1. 新建 NestJS App API 层
新建 [lib/api/app_nestjs.api.dart](file:///g:/project/flutter-app/lib/api/app_nestjs.api.dart)：
- `getAppList({page=1, pageSize=100, appType?})` → `GET /api/app/query`
- `getAppDetail(String id)` → `GET /api/app/detail/:id`
- 两个方法都用 `http.get`，传入 `Options(headers: {'Authorization': 'Bearer ${Get.find<AuthController>().token}'})`
- 返回 `Map<String, dynamic>`（与现有 `AppApi` 风格一致）

### 2. 重构本地数据库 AppSql
修改 [lib/sql/app_sql.dart](file:///g:/project/flutter-app/lib/sql/app_sql.dart)：

**保留**现有 `app_shops` 表（旧 lmes 数据，向后兼容，不动）。

**新增** `favorite_app` 表（常用应用，NestJS 结构），数据库 version 1→2：
```sql
CREATE TABLE favorite_app (
  app_id        TEXT PRIMARY KEY,   -- NestJS app.id
  app_code      TEXT,               -- 用于解压目录名
  app_name      TEXT,
  app_type      TEXT,               -- app / h5 / mini_program
  icon_file_id  TEXT,               -- 图标文件 id（拼接 perm-stream url）
  version       TEXT,               -- 本地记录的版本号
  access_url    TEXT,               -- 最新版本 accessUrl（缓存）
  package_file_id TEXT,             -- 最新版本 packageFileId（缓存）
  local_path    TEXT,               -- zip 解压后的本地目录（url 类型为空）
  create_time   INTEGER,
  update_time   INTEGER
)
```
- `onCreate`：建两张表（新装时）
- `onUpgrade(oldVersion < 2)`：`CREATE TABLE favorite_app ...`（升级时只加新表，不删旧表）
- 新增方法：
  - `Future<List<Map>> getFavorites()` — 查全部常用
  - `Future<Map?> getFavoriteByAppId(String appId)`
  - `Future<int> insertFavorite(Map app)` — conflictAlgorithm.replace
  - `Future<int> deleteFavorite(String appId)`
  - `Future<int> updateFavoriteVersion(String appId, String version, {accessUrl, packageFileId, localPath})`

### 3. 重构 MyAppController
重写 [lib/pages/home/components/my_app_controller.dart](file:///g:/project/flutter-app/lib/pages/home/components/my_app_controller.dart)：

**响应式状态**：
- `RxList<Map> favorites` — 常用应用（本地数据库）
- `RxList<Map> allApps` — 全部应用（NestJS）
- `RxBool isLoading` / `RxMap<String, bool> loadingAppIds` — 每个应用打开时的 loading 状态（按 appId 索引）

**方法**：
- `onInit()` → `loadFavorites()` + `loadAllApps()`
- `loadFavorites()` → `db.getFavorites()` 赋值 `favorites`
- `loadAllApps()` → `AppNestjsApi.getAppList()` 赋值 `allApps`，并标记每个是否已常用（`_isFavorite(appId)`）
- `addToFavorites(app)` → 从 `app.latestVersion` 提取 version/accessUrl/packageFileId，`db.insertFavorite(...)`，刷新 `favorites`
- `removeFromFavorites(appId)` → `db.deleteFavorite(appId)`，可选删除本地解压目录 `{docsDir}/app/{appCode}`，刷新 `favorites`
- `openApp(app)` — 核心，见下

**openApp 版本检查与下载逻辑**：
```
openApp(app):
  loadingAppIds[app.id] = true
  localFav = db.getFavoriteByAppId(app.id)
  localVersion = localFav?.version
  detail = AppNestjsApi.getAppDetail(app.id)
  remoteVersion = detail.latestVersion.version

  if accessUrl 有值:  // url 类型
    if localVersion != remoteVersion:
      显示 loading → webview 加载 accessUrl → db.updateFavoriteVersion(app.id, remoteVersion, accessUrl)
    else:
      webview 加载 accessUrl（本地缓存 url）
    Get.toNamed('/webapp', arguments: {type:'url', target: accessUrl, appId, version: remoteVersion})

  else if packageFileId 有值:  // zip 类型
    localPath = {docsDir}/app/{appCode}
    if localVersion == remoteVersion && index.html 存在于 localPath:
      直接打开 localPath/index.html
    else:
      显示 loading
      zipUrl = baseUrl + /api/file/perm-stream/{packageFileId}
      zipFile = dio.download(zipUrl, tempZip)
      ZipUtils.extractZipFile(zipFile, targetDirectory: localPath)
      db.updateFavoriteVersion(app.id, remoteVersion, packageFileId, localPath)
      打开 localPath/index.html
    Get.toNamed('/webapp', arguments: {type:'local', target: localPath + '/index.html', appId, version: remoteVersion})

  loadingAppIds[app.id] = false
```
- 复用 [lib/utils/zipUtils.dart](file:///g:/project/flutter-app/lib/utils/zipUtils.dart) 的 `extractZipFile(File, targetDirectory)`
- 下载用 dio（已有依赖），下载到 `getTemporaryDirectory()`
- 图标 url 在 view 层用 `getIconUrl(iconFileId)` = `baseUrl + /api/file/perm-stream/$iconFileId` 拼接

### 4. 重构 MyAppView（上下分区）
重写 [lib/pages/home/components/my_app_view.dart](file:///g/project/flutter-app/lib/pages/home/components/my_app_view.dart)：

布局（`CustomScrollView` + `SliverList`，统一滚动）：
```
Scaffold(appBar: 'MyApp' + 右上角刷新按钮)
└─ CustomScrollView
   ├─ SliverToBoxAdapter: 标题「常用应用」
   ├─ SliverGrid(crossAxisCount:4): favorites
   │   每项: 图标 + 名称，点击 → controller.openApp(app)
   │        若 loadingAppIds[app.id] → 覆盖 CircularProgressIndicator
   ├─ SliverToBoxAdapter: 分割 + 标题「全部应用」
   └─ SliverGrid(crossAxisCount:4): allApps
       每项: 图标 + 名称 + 右上角 IconButton
            已常用 → Icons.remove_circle_outline（红）→ removeFromFavorites
            未常用 → Icons.add_circle_outline（蓝）→ addToFavorites
```
- 保留 `Obx` 响应式
- 移除旧的 `appshop_page` 跳转入口（AppBar 右上角 menu 改为刷新按钮）
- `/appshop` 路由可保留（旧页面），但 MyAppView 不再跳转

### 5. 重构 Webapp 页面
修改 [lib/pages/webapp/webapp.dart](file:///g/project/flutter-app/lib/pages/webapp/webapp.dart)：

- `initState` 读取 `Get.arguments`：`{type: 'url'|'local', target, appId, version}`
- `type == 'url'` → `controller.loadRequest(Uri.parse(target))`
- `type == 'local'` → `controller.loadFile(target)`
- 保留现有 `loadingProgress` / `LinearProgressIndicator` / JS 通道（Flutter/scan）
- 保留 `EditHtml` 注入逻辑（仅 local 类型，url 类型可选注入）
- 移除对旧 `db.getModuleById` / `PACKAGE_NAME` 的依赖

### 6. 路由调整
修改 [lib/routes/routes.dart](file:///g:/project/flutter-app/lib/routes/routes.dart)：
- `/webapp/:id` 保留兼容，但新调用改用 `/webapp`（无参）+ `arguments`
- 新增/修改 `GetPage(name: '/webapp', page: () => Webapp())`，Webapp 构造函数去掉 `required this.id`

## 不改动（保持向后兼容）
- 旧 `appshop_page.dart` / `AppApi`（lmes）/ `app_shops` 表 — 不动，避免影响其他引用
- `home_controller.dart` 的 `appVersion` 逻辑保留
- `mini_program_pull_down.dart` 复用 `MyAppController`，重构后自动适配（读取 `favorites` 而非 `items`）

## 验证方法（端到端）
1. `flutter analyze` 全部修改文件无 issue
2. 冷启动应用，进入「MyApp」tab：
   - 上半部「常用应用」初始为空（提示去添加）
   - 下半部「全部应用」从 NestJS 拉取，显示图标（perm-stream url）+ 名称 + 加号
3. 点全部应用某项加号 → 该项移到「常用应用」区，图标变减号
4. 点常用应用（url 类型）→ 进 webapp 加载远程 url；再次点开不重复下载
5. 点常用应用（zip 类型）→ 显示 loading → 下载 zip → 解压 → 加载 index.html
6. 在 NestJS 后台发布该应用新版本 → 再次点击常用应用 → loading 重新下载/加载 → 版本号更新
7. 点减号 → 从常用移除；zip 类型同时删除本地解压目录
8. 下拉聊天列表打开小程序抽屉 → 显示常用应用（与 MyApp 一致）

## 风险与备注
- **入口文件名**：zip 内入口假设为 `index.html`。若需自定义入口，后续在 `app_version` 加 `entryPath` 字段（本次不做）
- **图标 perm-stream**：需确保 `iconFileId` 对应文件是永久文件（已 confirm）。临时文件图标会过期，后台上传图标时需 confirm
- **网络失败**：openApp 下载/请求失败时 `loadingAppIds[id]=false` + toast 提示，不跳转
- **解压目录清理**：removeFromFavorites 删除 zip 应用时，`Directory(localPath).delete(recursive:true)` 清理沙箱
