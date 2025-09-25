import 'dart:ui';
import 'package:flutter/material.dart';
import './routes/routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'lang/app_localizations.dart';
import 'package:get/get.dart'; // 引入 GetX

void main() {
  FlutterError.onError = (details) {
    print('❌ FLUTTER ERROR: ${details.exception}');
    print('📋 STACK TRACE: ${details.stack}');
  };

  // 添加全局错误捕获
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
    return GetMaterialApp( // 使用 GetMaterialApp 替换 MaterialApp.router
      getPages: RouteList,
      initialRoute: '/',
      // 添加多语言支持配置
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // locale: Get.find<LocaleController>().locale, // 从控制器获取当前语言
      supportedLocales: const [
        Locale('en', ''),
        Locale('zh', 'CN'),
      ],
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