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
用到的Ui库
https://docs.getwidget.dev/ https://tdesign.tencent.com/flutter




Flutter 3.35.2 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 05db968908 (3 weeks ago) • 2025-08-25 10:21:35 -0700
Engine • hash abb725c9a5211af2a862b83f74b7eaf2652db083 (revision a8bfdfc394) (24 days ago) • 2025-08-22 23:51:12.000Z
Tools • Dart 3.9.0 • DevTools 2.48.0


https://anapi-uat.annto.com/api-oss/public/oss/file/hashDownload/1758009617342_2f09b650-92d3-11f0-a46a-0cda411d44b3.zip

https://gitcode.com/openharmony-tpc/flutter_flutter


'''
基本跳转	Get.to(NextPage())	跳转到新页面，新页面位于栈顶，可返回。	普通页面跳转。
Get.toNamed("/next")	通过路由名跳转，新页面位于栈顶，可返回。	使用命名路由的跳转。
替换跳转	Get.off(NextPage())	跳转到新页面，并关闭当前页面（替换栈顶）。	登录页跳转到主页，防止返回登录页。
Get.offNamed("/next")	通过路由名跳转，并关闭当前页面。	同Get.off，但用于命名路由。
清栈跳转	Get.offAll(NextPage())	跳转到新页面，并关闭所有之前页面。	退出应用前跳转到首页或清除所有中间页。
Get.offAllNamed("/next")	通过路由名跳转，并关闭所有之前页面。	同Get.offAll，但用于命名路由。
精准跳转	Get.offUntil(...)	跳转到新页面，并关闭栈内页面直到满足条件。	从购物流程中直接返回到商品主页。
Get.offNamedUntil("/next", ...)	通过路由名跳转，并关闭栈内页面直到满足条件。	同Get.offUntil，但用于命名路由。
Get.offAndToNamed("/next")	关闭当前页面，然后跳转到新页面。	在B页面关闭自身并跳转到C页面，从C返回A。
返回操作	Get.back()	返回上一个页面。	普通的返回操作。
Get.until(...)	返回到栈中第一个满足条件的页面。
'''

# 语言切换

```dart
  Get.updateLocale(Locale('en'));
```
语言文件响应使用
```dart
Text('message'.tr); // 必须这样才会响应， 其它使用方法不会响应该

```



