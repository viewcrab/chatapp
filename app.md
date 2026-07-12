# Flutter App 项目文档

## 一、项目概述

本项目是一个基于 Flutter + GetX 框架开发的跨平台应用，采用组件化架构设计，包含登录认证、消息中心、应用商店、用户管理等核心功能模块。

## 二、路由系统

### 2.1 路由定义方式

项目使用 **GetX** 框架进行路由管理，路由定义集中在 `lib/routes/routes.dart` 文件中。

#### 路由定义结构

```dart
final RouteList = [
GetPage(
    name: '/',                          // 路由名称
    page: () => LoginPage(),            // 页面组件
),
GetPage(
    name: '/home',                      // 需要登录的路由
    page: () => const HomePage(),
    middlewares: [AuthMiddleware()],    // 路由守卫
),
GetPage(
    name: '/webapp/:id',                // 带参数的路由
    page: () => Webapp(id: 1),
    middlewares: [AuthMiddleware()],
),
];
```

#### 路由列表总览

| 路由路径 | 页面组件 | 是否需要认证 | 说明 |
|---------|---------|-------------|------|
| `/` | `LoginPage` | 否 | 登录页（初始路由） |
| `/home` | `HomePage` | 是 | 首页（Tab容器） |
| `/appshop` | `AppshopPage` | 是 | 应用商店 |
| `/webapp/:id` | `Webapp` | 是 | Web应用页面（带参数） |
| `/browser` | `BrowserPage` | 否 | 浏览器页面 |
| `/wechat` | `WeChat` | 否 | 微信页面 |
| `/side/item` | `SideItem` | 否 | 侧边栏项 |
| `/waterfall` | `Waterfall` | 否 | 瀑布流页面 |
| `/loading` | `LoadingPage` | 否 | 加载页面 |
| `/settings` | `SettingsPage` | 否 | 设置页面 |
| `/profile` | `ProfilePage` | 否 | 个人资料页 |
| `/sql` | `SqlPage` | 否 | 数据库管理页 |
| `/sql/create/user` | `CreateUserPage` | 否 | 创建用户页 |
| `/user/info` | `UserInfo` | 是 | 用户信息页 |
| `/user/code` | `UserCode` | 是 | 用户代码页 |
| `/user/setting` | `UserSetting` | 是 | 用户设置页 |
| `/scanner` | `ScannerPage` | 是 | 扫码页面 |

### 2.2 路由配置

在 `lib/main.dart` 中配置 `GetMaterialApp`：

```dart
return GetMaterialApp(
getPages: RouteList,                    // 路由列表
initialRoute: '/',                      // 初始路由
navigatorObservers: [routeObserver],    // 路由观察者
defaultTransition: Transition.rightToLeft, // 默认过渡动画
routingCallback: (Routing? routing) {   // 路由回调
    print('[路由调试] 当前路由: ${routing?.current}');
    print('[路由调试] 前一个路由: ${routing?.previous}');
},
);
```

### 2.3 路由守卫（AuthMiddleware）

项目实现了认证中间件，用于保护需要登录的页面：

```dart
class AuthMiddleware extends GetMiddleware {
@override
RouteSettings? redirect(String? route) {
    // 检查全局 token 是否存在
    return Global().token.length > 0 ? null : RouteSettings(name: '/login');
}
}
```

**工作原理**：当用户访问需要认证的路由时，中间件会检查 `Global().token` 是否存在，若不存在则重定向到登录页。

### 2.4 路由观察者（WatchRouterObserver）

用于监听路由变化事件：

```dart
class WatchRouterObserver extends RouteObserver<PageRoute<dynamic>> {
late String closePage = '';
late String enterPage = '';

@override
void didPush(Route route, Route? previousRoute) {
    if (route.settings.name != null) {
    enterPage = route.settings.name as String;
    print('路由被推入: ${route.settings.name}');
    }
    super.didPush(route, previousRoute);
}

@override
void didPop(Route route, Route? previousRoute) {
    if (route.settings.name != null) {
    closePage = route.settings.name as String;
    }
    super.didPop(route, previousRoute);
}
}
```

## 三、页面跳转方式

项目中使用以下几种路由跳转方式：

### 3.1 基础跳转

```dart
// 导航到新页面，保留当前页面在栈中
Get.toNamed('/user/info');

// 导航到带参数的页面
Get.toNamed('/webapp/${id}');
```

### 3.2 替换跳转

```dart
// 替换当前页面（登录成功后使用）
Get.offAllNamed("/home");
```

**使用场景**：登录成功后清除登录页，防止用户返回登录页。

### 3.3 路由参数传递

路由定义：
```dart
GetPage(
name: '/webapp/:id',
page: () => Webapp(id: 1),
);
```

获取参数：
```dart
// 在目标页面中获取参数
final id = Get.parameters['id'];
```

### 3.4 带过渡动画的跳转

```dart
GetPage(
name: '/scanner',
page: () => const ScannerPage(),
transition: Transition.zoom,  // 缩放动画
middlewares: [AuthMiddleware()],
);
```

### 3.5 页面内 Tab 切换

首页使用 `TabBarView` 实现底部导航：

```dart
TabBarView(
controller: _tabController,
children: [
    TabMessage(items: messages),
    MyApp(key: _childKey),
    My()
],
)
```

## 四、主要业务逻辑

### 4.1 登录流程

```mermaid
flowchart TD
A[用户打开App] --> B[进入LoginPage]
B --> C{检查记住密码}
C -->|是| D[自动填充账号密码]
C -->|否| E[输入账号密码]
D --> F[点击登录]
E --> F
F --> G[调用CommonApi.loginUser]
G --> H{登录成功?}
H -->|是| I[保存登录状态到Global]
I --> J[调用CommonApi.getUserMessage]
J --> K[Get.offAllNamed /home]
H -->|否| L[显示错误提示]
```

**代码位置**：`lib/pages/login/login_page.dart:97`

```dart
// 登录成功后的跳转
if (res['code'] == '0') {
Global().updateToken(res['data']['accessToken']);
Global().updateUserCode(res['data']['userCode']);
Global().updateUserName(res['data']['userName']);
Get.offAllNamed("/home");  // 清除所有页面并跳转到首页
}
```

### 4.2 全局状态管理

使用 `Global` 单例类管理全局状态：

```dart
class Global {
static final Global _instance = Global._internal();
factory Global() => _instance;

// 用户信息
String userName = '';
String token = '';
String userCode = '';
String parkCode = '';
String orgId = '';
String orgName = '';
String userId = '';

List<Map<String, dynamic>> parkList = [];

// 更新方法
void updateToken(String value) { token = value; }
void updateUserCode(String value) { userCode = value; }
// ... 其他更新方法
}
```

**使用方式**：
```dart
// 设置值
Global().updateToken('xxx');

// 获取值
final token = Global().token;
```

### 4.3 页面生命周期监听

首页 `HomePage` 实现了路由生命周期监听：

```dart
class _HomePage extends State<HomePage> with RouteAware {
@override
void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)! as PageRoute);
}

@override
void didPopNext() {
    super.didPopNext();
    // 从其他页面返回时刷新数据
    if (PageRestart().myApp) {
    _childKey.currentState?.restartData();
    PageRestart().updateMyApp(false);
    }
}

@override
void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
}
}
```

### 4.4 应用管理逻辑

`MyApp` 页面管理用户已安装的应用：

1. **数据获取**：从本地数据库 `AppSql` 读取已安装应用
2. **分类展示**：按 `PARENT_MODULE_NAME` 分类展示
3. **应用操作**：支持打开、删除、下载操作

```dart
// 打开应用
Get.toNamed('/webapp/${id}');

// 删除应用
await db.deleteModule(id);

// 下载应用
final res = await AppApi.getApp(ID: id);
await ZipUtils.extractBase64Zip(res['data']['FILE_BODY'], id);
await db.insertModule(item);
```

### 4.5 消息中心逻辑

`TabMessage` 页面展示消息列表：

```dart
Future<void> getMessage() async {
final res = await CommonApi.getMessage(industryParkCode: Global().parkCode);
final items = res['data'].cast<Map<String, dynamic>>();

// 根据订单类型分类
items.forEach((item) {
    switch(item['orderType']) {
    case 1: // 到货接收
        newMessages.add({'label': '到货接收', 'sum': item['orderNum']});
        break;
    case 2: // 退货接收
        newMessages.add({'label': '退货接收', 'sum': item['orderNum']});
        break;
    // ... 其他类型
    }
});
}
```

## 五、项目架构

### 5.1 架构设计原则

本项目采用 **分层架构 + 组件化设计**，遵循以下原则：

| 原则 | 说明 |
|-----|------|
| **单一职责** | 每个模块/组件只负责一个功能领域 |
| **高内聚低耦合** | 模块内部紧密协作，模块间依赖最小化 |
| **可扩展性** | 预留扩展点，便于新增功能模块 |
| **代码复用** | 抽取通用组件和工具类，避免重复代码 |

### 5.2 架构层次图

```
┌─────────────────────────────────────────────────────────────────┐
│                        UI 层 (Presentation)                    │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │   Pages     │  │ Components  │  │   Widgets   │            │
│  │  (页面视图) │  │  (通用组件) │  │  (基础控件) │            │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘            │
└─────────┼────────────────┼────────────────┼─────────────────────┘
          │                │                │
┌─────────▼────────────────▼────────────────▼─────────────────────┐
│                      业务层 (Business)                         │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │   Routes    │  │   Global    │  │    API      │            │
│  │  (路由管理) │  │ (全局状态)  │  │  (接口调用) │            │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘            │
└─────────┼────────────────┼────────────────┼─────────────────────┘
          │                │                │
┌─────────▼────────────────▼────────────────▼─────────────────────┐
│                      数据层 (Data)                             │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │    SQL      │  │    HTTP     │  │   Utils     │            │
│  │ (本地存储)  │  │ (网络请求)  │  │  (工具类)   │            │
│  └─────────────┘  └─────────────┘  └─────────────┘            │
└─────────────────────────────────────────────────────────────────┘
```

### 5.3 目录结构详解

```
lib/
├── api/                 # 接口层 - 封装所有 API 调用
│   ├── app.api.dart         # 应用商店相关接口
│   └── common.api.dart      # 通用接口（登录、用户信息等）
├── components/          # 通用组件 - 可复用的 UI 组件
│   ├── elButton/            # Element UI 风格按钮组件
│   │   └── el_button.dart
│   ├── form/                # 表单配置组件
│   │   └── itv_form_config.dart
│   ├── cell_bar.dart        # 单元格栏组件
│   ├── click_card.dart      # 可点击卡片组件
│   ├── click_link.dart      # 可点击链接组件
│   └── loading.dart         # 加载状态组件
├── config/              # 配置层 - 全局配置项
│   └── config.dart          # 应用配置（API 地址等）
├── global/              # 全局状态层 - 单例状态管理
│   ├── global.dart          # 用户登录状态、Token 等
│   └── page.dart            # 页面级状态管理
├── http/                # 网络层 - HTTP 请求封装
│   └── http.dart            # 统一请求拦截、响应处理
├── lang/                # 国际化层 - 多语言支持
│   ├── app_en.arb           # 英文资源文件
│   ├── app_zh.arb           # 中文资源文件
│   ├── app_localizations.dart
│   ├── app_localizations_en.dart
│   ├── app_localizations_zh.dart
│   └── lang.dart            # 多语言控制器
├── pages/               # 页面层 - 业务页面
│   ├── home/                # 首页模块
│   │   ├── components/
│   │   │   ├── my.dart          # "我的"子页面
│   │   │   ├── my_app.dart      # 应用列表子页面
│   │   │   ├── tab.dart         # Tab 底部导航
│   │   │   └── tab_message.dart # 消息中心子页面
│   │   └── home_page.dart       # 首页容器
│   ├── login/               # 登录模块
│   │   └── login_page.dart
│   ├── user/                # 用户模块
│   │   ├── code/               # 用户二维码页面
│   │   ├── info/               # 用户信息页面
│   │   └── setting/            # 用户设置页面
│   ├── appshop/             # 应用商店模块
│   ├── browser/             # 浏览器模块
│   ├── code/                # 扫码模块
│   ├── side_item/           # 侧边栏模块
│   ├── sql/                 # 数据库管理模块
│   ├── waterfall/           # 瀑布流模块
│   ├── webapp/              # Web 应用模块
│   ├── wechat/              # 微信模块
│   ├── loading/             # 加载页面
│   ├── index_page.dart
│   ├── profile_page.dart
│   └── settings_page.dart
├── routes/              # 路由层 - 路由配置与守卫
│   ├── routes.dart          # 路由定义列表
│   └── watch_router.dart    # 路由观察者
├── sql/                 # 数据层 - SQLite 数据库操作
│   ├── app_sql.dart          # 应用数据 CRUD
│   └── sql.dart              # 数据库基础操作
├── style/               # 样式层 - 全局样式定义
│   └── text_style.dart       # 文本样式配置
├── utils/               # 工具层 - 通用工具函数
│   ├── SavePower.dart        # 省电相关工具
│   ├── edit_html.dart        # HTML 编辑工具
│   ├── miniapp.dart          # 小程序相关工具
│   ├── rsa.dart              # RSA 加密工具
│   └── zipUtils.dart         # ZIP 压缩解压工具
└── main.dart            # 应用入口
```

### 5.4 各层职责说明

| 层级 | 职责 | 核心文件 |
|-----|------|---------|
| **UI 层** | 页面展示、用户交互、状态渲染 | `pages/*`, `components/*` |
| **路由层** | 页面导航、路由守卫、生命周期监听 | `routes/routes.dart`, `routes/watch_router.dart` |
| **业务层** | 业务逻辑处理、状态管理、API 调用 | `api/*`, `global/global.dart` |
| **数据层** | 网络请求、本地存储、数据处理 | `http/http.dart`, `sql/*`, `utils/*` |
| **配置层** | 全局配置、多语言资源 | `config/config.dart`, `lang/*` |

### 5.5 核心模块关系图

```mermaid
flowchart TD
    A[main.dart] --> B[GetMaterialApp]
    B --> C[routes.dart]
    B --> D[Global]
    B --> E[Lang]
    
    C --> F[RouteList]
    C --> G[AuthMiddleware]
    C --> H[WatchRouterObserver]
    
    F --> I[LoginPage]
    F --> J[HomePage]
    F --> K[其他页面]
    
    I --> L[CommonApi.loginUser]
    L --> M[http.dart]
    M --> N[服务器]
    
    J --> O[TabBarView]
    O --> P[TabMessage]
    O --> Q[MyApp]
    O --> R[My]
    
    Q --> S[AppApi.getAppList]
    Q --> T[AppSql]
    T --> U[(SQLite)]
    
    R --> V[Get.toNamed]
    V --> W[UserInfo/UserCode/UserSetting]
```

### 5.6 数据流说明

#### 5.6.1 登录流程数据流向

```
用户输入 → LoginPage → CommonApi.loginUser → http.dart → 服务器
                                                        ↓
服务器响应 ← http.dart ← CommonApi.loginUser ← LoginPage → Global (保存Token)
                                                          ↓
                                                      Get.offAllNamed('/home')
```

#### 5.6.2 应用管理数据流向

```
首页进入 → MyApp → AppSql.getAllModules → SQLite (读取已安装应用)
                                           ↓
                                   AppApi.getAppList → 服务器 (获取应用列表)
                                                       ↓
                                                  数据合并展示
                                                       ↓
                                            点击应用 → Get.toNamed('/webapp/:id')
```

### 5.7 核心组件说明

| 组件 | 路径 | 功能说明 |
|-----|------|---------|
| **Global** | `lib/global/global.dart` | 单例状态管理，存储用户信息和 Token |
| **AuthMiddleware** | `lib/routes/routes.dart` | 路由守卫，检查登录状态 |
| **WatchRouterObserver** | `lib/routes/watch_router.dart` | 路由观察者，监听页面进出 |
| **AppSql** | `lib/sql/app_sql.dart` | 应用数据库操作封装 |
| **CommonApi** | `lib/api/common.api.dart` | 通用接口封装（登录、用户信息） |
| **AppApi** | `lib/api/app.api.dart` | 应用商店接口封装 |
| **ClickLink** | `lib/components/click_link.dart` | 可点击链接组件 |

## 六、核心依赖

| 依赖 | 版本 | 用途 |
|-----|------|------|
| `get` | ^4.6.5 | 路由管理、状态管理 |
| `shared_preferences` | ^2.2.2 | 本地存储（记住密码） |
| `flutter_localizations` | - | 多语言支持 |

## 七、路由调试

项目内置路由调试功能，在 `GetMaterialApp` 的 `routingCallback` 中输出路由变化日志：

```dart
routingCallback: (Routing? routing) {
print('[路由调试] 移除: ${routing?.isBack}');
print('[路由调试] 当前路由: ${routing?.current}');
print('[路由调试] 前一个路由: ${routing?.previous}');
print('[路由调试] 路由类型: ${routing?.route}');
}
```

## 八、总结

本项目采用 GetX 框架实现路由管理，具有以下特点：

1. **集中式路由定义**：所有路由集中在 `routes.dart` 中，便于维护
2. **路由守卫机制**：通过 `AuthMiddleware` 保护需要认证的页面
3. **多种跳转方式**：支持普通跳转、替换跳转、带参数跳转
4. **路由生命周期监听**：通过 `RouteObserver` 监听页面进出事件
5. **全局状态管理**：使用单例模式管理用户登录状态和全局配置