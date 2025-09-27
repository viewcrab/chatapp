import 'package:flutter/widgets.dart';
class WatchRouterObserver extends RouteObserver<PageRoute<dynamic>> {

  late String closePage ='';
  late String enterPage = '';

  @override
  void didPush(Route route, Route? previousRoute) {
    if (route.settings.name != null) {
      enterPage = route.settings.name as String;
      print('路由被推入: ${route.settings.name}');
    }
    super.didPush(route, previousRoute);
    // 自定义逻辑：当新路由被推入时执行
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (route.settings.name != null) {
      closePage = route.settings.name as String;
      print('路由被推入: ${route.settings.name}');
    }
    super.didPop(route, previousRoute);
    // 自定义逻辑：当路由被弹出时执行
  }

  String getClosePage() {
    return closePage;
  }
  String getEnterPage() {
    return enterPage;
  }
// 还可以重写 didReplace、didRemove 等方法
}