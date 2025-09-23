import 'dart:ui';

import 'package:flutter/material.dart';
import './routes/routes.dart';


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
    return MaterialApp.router(routerConfig: RouteList);
  }
}