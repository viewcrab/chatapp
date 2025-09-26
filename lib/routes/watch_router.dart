import 'package:flutter/widgets.dart';
class WatchRouterObserver extends RouteObserver<PageRoute<dynamic>> {

  late String closePage ='';
  late String enterPage = '';

  @override
  void didPush(Route route, Route? previousRoute) {
    enterPage = route.settings.name as String;
    super.didPush(route, previousRoute);
    // 自定义逻辑：当新路由被推入时执行
    print('路由被推入: ${route.settings.name}');
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    closePage = route.settings.name as String;
    super.didPop(route, previousRoute);
    print('路由被推出: ${route.settings.name}');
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