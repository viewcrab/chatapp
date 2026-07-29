// lib/app/middleware/auth_middleware.dart
import 'package:get/get.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:flutter/material.dart'; 

class AuthMiddleware extends GetMiddleware {
  // 设置优先级，数字越小优先级越高
  @override
  int? get priority => 0;

  // 路由跳转前拦截
  @override
  RouteSettings? redirect(String? route) {
    // 获取 UserController 实例
    final userController = Get.find<AuthController>();
    // 检查是否已登录
    final isLoggedIn = userController.isLoggedIn;
    // 定义需要不需登录的路由
    final authRequiredRoutes = [
      '/login',
      // 添加其他不需要登录的路由
    ];

    // 如果未登录且访问需要登录的路由，跳转到登录页
    if (!isLoggedIn && !authRequiredRoutes.contains(route)) {
      print('⚠️ 未登录，拦截跳转到登录页');
      // 携带当前路由，登录后可跳转回来
      return RouteSettings(name: '/login', arguments: {'redirect': route});
    }

    // 如果已登录但访问登录页，跳转到首页（避免重复登录）
    if (isLoggedIn && route == '/login') {
      print('✅ 已登录，跳转到首页');
      return RouteSettings(name: '/home');
    }

    // 放行
    return null;
  }

  // 路由跳转后调用（可选）
  @override
  void onPageDispose() {
    // 页面销毁时调用
    print('页面已销毁');
  }
}