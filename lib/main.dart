import 'dart:ui';
import 'package:flutter/material.dart';
import './routes/routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'lang/app_localizations.dart';
import 'package:get/get.dart'; // 引入 GetX
import 'package:itv/lang/lang.dart';


void main() {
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

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp( // 使用 GetMaterialApp 替换my MaterialApp.router
      getPages: RouteList,
      initialRoute: '/',
      navigatorObservers: [routeObserver],
      defaultTransition: Transition.rightToLeft,
      routingCallback: (Routing? routing) {
        print('[路由调试] 移除: ${routing?.isBack}');
        print('[路由调试] 当前路由: ${routing?.current}');
        print('[路由调试] 前一个路由: ${routing?.previous}');
        print('[路由调试] 路由类型: ${routing?.route}');
      },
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