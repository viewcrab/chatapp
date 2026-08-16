fluterapp
A new Flutter project.

Getting Started
This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

Lab: Write your first Flutter app
Cookbook: Useful Flutter samples
For help getting started with Flutter development, view the online documentation, which offers tutorials, samples, guidance on mobile development, and a full API reference.

flutter run -d web-server --web-port 8080
flutter run -d web-server --web-port 8080 --verbose
flutter run -d web-server --web-port 8080 --debug
flutter pub add go_route # 添加依赖
flutter clean          # 清理构建文件
flutter pub cache repair  # 修复pub缓存
flutter pub get        # 重新获取依赖

flutter pub downgrade tdesign_flutter 1.2.0  # 降级
flutter pub upgrade tdesign_flutter 0.2.4 # 升级
# 用到的Ui库
https://docs.getwidget.dev/ https://tdesign.tencent.com/flutter

# dart flutter版本

Flutter 3.35.2 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 05db968908 (3 weeks ago) • 2025-08-25 10:21:35 -0700
Engine • hash abb725c9a5211af2a862b83f74b7eaf2652db083 (revision a8bfdfc394) (24 days ago) • 2025-08-22 23:51:12.000Z
Tools • Dart 3.9.0 • DevTools 2.48.0


https://anapi-uat.annto.com/api-oss/public/oss/file/hashDownload/1758009617342_2f09b650-92d3-11f0-a46a-0cda411d44b3.zip

https://gitcode.com/openharmony-tpc/flutter_flutter

+ 基本跳转	Get.to(NextPage())	跳转到新页面，新页面位于栈顶，可返回。	普通页面跳转。
+ Get.toNamed("/next")	通过路由名跳转，新页面位于栈顶，可返回。	使用命名路由的跳转。
+ 替换跳转	Get.off(NextPage())	跳转到新页面，并关闭当前页面（替换栈顶）。	登录页跳转到主页，防止返回登录页。
+ Get.offNamed("/next")	通过路由名跳转，并关闭当前页面。	同Get.off，但用于命名路由。
+ 清栈跳转	Get.offAll(NextPage())	跳转到新页面，并关闭所有之前页面。	退出应用前跳转到首页或清除所有中间页。
+ Get.offAllNamed("/next")	通过路由名跳转，并关闭所有之前页面。	同Get.offAll，但用于命名路由。
+ 精准跳转	Get.offUntil(...)	跳转到新页面，并关闭栈内页面直到满足条件。	从购物流程中直接返回到商品主页。
+ Get.offNamedUntil("/next", ...)	通过路由名跳转，并关闭栈内页面直到满足条件。	同Get.offUntil，但用于命名路由。
+ Get.offAndToNamed("/next")	关闭当前页面，然后跳转到新页面。	在B页面关闭自身并跳转到C页面，从C返回A。
+ 返回操作	Get.back()	返回上一个页面。	普通的返回操作。
+ Get.until(...)	返回到栈中第一个满足条件的页面。


# 语言切换

```dart
  Get.updateLocale(Locale('en'));
```
语言文件响应使用
```dart
Text('message'.tr); // 必须这样才会响应， 其它使用方法不会响应该

```

## widnow切换源
```
[Environment]::SetEnvironmentVariable("PUB_HOSTED_URL", "https://pub.flutter-io.cn", "User")

# 设置 Flutter 资源存储镜像（引擎、Dart SDK 等）
[Environment]::SetEnvironmentVariable("FLUTTER_STORAGE_BASE_URL", "https://storage.flutter-io.cn", "User")
```

### 📦 常用依赖管理命令

| 命令                            | 作用                           | 使用场景                                                     |
| :------------------------------ | :----------------------------- | :----------------------------------------------------------- |
| **`flutter pub get`**           | 根据 `pubspec.yaml` 下载依赖包 | **最常用**。当你刚克隆项目或修改了依赖配置后，运行此命令。   |
| **`flutter pub upgrade`**       | 将依赖包更新到**最新兼容版本** | 想更新所有依赖到最新版，同时保持与 `pubspec.yaml` 中的版本约束兼容。 |
| **`flutter pub outdated`**      | 检查哪些依赖包有新版本         | 在决定执行 `upgrade` 前，先看看哪些包可以更新。              |
| **`flutter pub add [包名]`**    | 添加一个新依赖并自动下载       | 例如：`flutter pub add http`，会自动帮你修改 `pubspec.yaml` 并执行 `get`。 |
| **`flutter pub remove [包名]`** | 移除一个已有的依赖             | 同时会从 `pubspec.yaml` 和本地项目中删除该依赖。             |


```cmd
# 查看全局版本
fvm global
# 换全局版本
fvm global 3.22.3

# 检查实际生效的版本
fvm flutter --version

# 1. 清理之前的构建缓存
flutter clean

# 2. 重新获取依赖
flutter pub get

# 添加一个包
flutter pub add http


# 3. 运行项目
flutter run

# flutter SDK地址
~\flutter_sdk\bin\cache\dart-sdk
# 查看可运行的设备
flutter devices
# 运行在 Android 模拟器上
flutter run -d emulator-5554

# 运行在 Windows 桌面
flutter run -d windows

# 运行在 Chrome 浏览器
flutter run -d chrome
flutter run -d chrome --web-port=9000

# 运行在 Edge 浏览器
flutter run -d edge

# 打包
flutter build apk --release --no-tree-shake-icons
```