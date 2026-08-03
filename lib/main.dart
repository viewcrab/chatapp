import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/service/desktop_shortcut_service.dart';
import 'package:itv/service/web_socket_service.dart';
import 'package:itv/pages/call/call_controller.dart';
import './routes/routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'lang/app_localizations.dart';
import 'package:get/get.dart'; // 引入 GetX
import 'package:itv/lang/lang.dart';
// 条件导入：Web 平台用 sqflite_common_ffi_web，其他平台用 stub
import 'utils/sqflite_web_factory.dart'
    if (dart.library.html) 'utils/sqflite_web_factory_web.dart';

void main() async {
  // 确保 Flutter 绑定初始化（runApp 前 await native 调用必须）
  WidgetsFlutterBinding.ensureInitialized();
  // Web 平台：sqflite 原生插件不支持 Web，改用 sqflite_common_ffi_web
  // （基于 SQLite WASM + IndexedDB，桌面/移动仍用原生 sqflite）
  initSqfliteWebFactory();

  FlutterError.onError = (details) {
    print('❌ FLUTTER ERROR: ${details.exception}');
    print('📋 STACK TRACE: ${details.stack}');
  };

  // 添加全局错误 捕获
  PlatformDispatcher.instance.onError = (error, stack) {
    print('🚨 GLOBAL ERROR: $error');
    print('📋 STACK TRACE: $stack');
    return true;
  };
  await GetStorage.init();
  // 读取桌面快捷方式冷启动参数（Android）+ 注册热启动监听
  await DesktopShortcutService.instance.init();
  runApp(const MyApp());
}

// ✅ 在类外部定义路由处理函数
void handleRouting(Routing? routing) {
  // 防止在路由跳转过程中重复触发
  if (routing?.isBack == true) return;

  // 防止在 TabBarView 切换时触发
  final currentRoute = routing?.current ?? '';
  if (currentRoute.contains('/home')) return; // HomePage 相关路由不处理

  try {
    final authController = Get.find<AuthController>();
    final isLoggedIn = authController.isLoggedIn;
    const publicRoutes = ['/login', '/register'];
    print('是否登录：$isLoggedIn');
    // 如果未登录且访问非公开页面 → 拦截
    if (!isLoggedIn && !publicRoutes.contains(currentRoute)) {
      // 避免无限循环
      if (currentRoute != '/login') {
        print('🔒 拦截：未登录用户访问 $currentRoute');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed('/login');
        });
      }
      return;
    }
    // 如果已登录但访问登录页 → 重定向到首页
    if (isLoggedIn && currentRoute == '/login') {
      print('✅ 已登录，重定向到首页');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.offAllNamed('/home');
      });
      return;
    }

    print('[路由调试] 当前路由: ${routing?.current}');
    print('[路由调试] 前一个路由: ${routing?.previous}');
  } catch (e) {
    // 如果 AuthController 还未初始化，忽略
    print('⚠️ 路由拦截器未就绪: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 桌面快捷方式冷启动时，直接以 /webapp 为初始路由
    final hasLaunch =
        DesktopShortcutService.instance.peekLaunch()?['appId']?.isNotEmpty ??
            false;
    return GetMaterialApp(
      // 使用 GetMaterialApp 替换my MaterialApp.router
      getPages: RouteList,
      initialRoute: hasLaunch ? '/webapp' : '/',
      navigatorObservers: [routeObserver],
      initialBinding: BindingsBuilder(() {
        Get.put(AuthController(), permanent: true);
        final ws = Get.put<WebSocketService>(WebSocketService(), permanent: true);
        // 全局来电监听：收到对方 webrtc:connect REQUEST 时跳转到 /call
        // 不导入 CallController 避免循环依赖，由 /call 路由 binding 自行创建
        // 双重防重导航：CallController 已注册 + 当前路由为 /call
        ws.onWebRTCConnectRequest((data) {
          if (Get.isRegistered<CallController>()) return;
          if (Get.currentRoute == '/call') return;
          Get.toNamed('/call', arguments: {
            'from': data['from'],
            'fromName': data['fromName'] ?? data['from'],
            'callType': data['callType'] ?? 'video',
            'direction': 'incoming',
          });
        });
      }),
      defaultTransition: Transition.rightToLeft,
      routingCallback: handleRouting,
      // 添加多语言支持配置
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // locale: Get.find<LocaleController>().locale, // 从控制器获取当前语言
      translations: Lang(),
      locale: const Locale('zh'), // 默认语言
      fallbackLocale: const Locale('zh'), // 当指定语言不存在时使用的备用语言
      localeResolutionCallback: (locale, supportedLocales) {
        for (var supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale?.languageCode) {
            return supportedLocale;
          }
        }
        return supportedLocales.first;
      },
    );
  }
}
