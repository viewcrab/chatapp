import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/service/desktop_shortcut_service.dart';
import 'package:itv/service/web_socket_service.dart';
import 'package:itv/service/network_service.dart';
import 'package:itv/pages/call/call_controller.dart';
import './routes/routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'lang/app_localizations.dart';
import 'package:get/get.dart';
import 'package:itv/lang/lang.dart';
import 'package:itv/pages/home/home_controller.dart';
import 'package:itv/pages/home/components/message_user_controller.dart';
import 'package:itv/pages/home/components/contact_controller.dart';
import 'utils/sqflite_web_factory.dart'
    if (dart.library.html) 'utils/sqflite_web_factory_web.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initSqfliteWebFactory();

  FlutterError.onError = (details) {
    print('❌ FLUTTER ERROR: ${details.exception}');
    print('📋 STACK TRACE: ${details.stack}');
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    print('🚨 GLOBAL ERROR: $error');
    print('📋 STACK TRACE: $stack');
    return true;
  };
  await GetStorage.init();
  await DesktopShortcutService.instance.init();
  runApp(const MyApp());
}

void handleRouting(Routing? routing) {
  if (routing?.isBack == true) return;

  final currentRoute = routing?.current ?? '';
  if (currentRoute.contains('/home')) return;

  try {
    final authController = Get.find<AuthController>();
    final isLoggedIn = authController.isLoggedIn;
    const publicRoutes = ['/login', '/register'];
    print('是否登录：$isLoggedIn');
    if (!isLoggedIn && !publicRoutes.contains(currentRoute)) {
      if (currentRoute != '/login') {
        print('🔒 拦截：未登录用户访问 $currentRoute');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed('/login');
        });
      }
      return;
    }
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
    print('⚠️ 路由拦截器未就绪: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final hasLaunch =
        DesktopShortcutService.instance.peekLaunch()?['appId']?.isNotEmpty ??
            false;
    return GetMaterialApp(
      getPages: RouteList,
      initialRoute: hasLaunch ? '/webapp' : '/',
      navigatorObservers: [routeObserver],
      initialBinding: BindingsBuilder(() {
        Get.put(AuthController(), permanent: true);

        // 先初始化 WebSocketService
        final ws = Get.put(WebSocketService(), permanent: true);

        // ✅ 移除 <NetworkService> 泛型参数
        final networkService = Get.put(
          NetworkService(),
          permanent: true,
        );
        networkService.onReconnect = () {
          // 重新获取消息列表
          if (Get.isRegistered<HomeController>()) {
            final homeController = Get.find<HomeController>();
            homeController.getMessage();
          }
          // 刷新最近对话列表
          if (Get.isRegistered<MessageUserController>()) {
            final msgController = Get.find<MessageUserController>();
            msgController.fetchRecentConversations();
          }
          // 刷新通讯录在线状态
          if (Get.isRegistered<ContactController>()) {
            final contactController = Get.find<ContactController>();
            contactController.fetchUsers(reset: true);
          }
        };

        // 全局来电监听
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
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      translations: Lang(),
      locale: const Locale('zh'),
      fallbackLocale: const Locale('zh'),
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