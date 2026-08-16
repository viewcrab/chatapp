// controllers/my_controller.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/qr_login.api.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/global/global.dart';

class MyController extends GetxController {
  // 响应式数据
  final authController = Get.find<AuthController>();
  var userName = ''.obs;
  var userAvatar = 'assets/touxiang@3x.png'.obs;

  @override
  void onInit() {
    super.onInit();
    // 初始化用户信息
    loadUserInfo();
  }
  
  // 加载用户信息
  void loadUserInfo() {
    userName.value = authController.nickName ?? authController.name ?? '未命名';
    // 如果有头像URL，可以在这里设置
    // userAvatar.value = Global().userAvatar ?? 'assets/touxiang@3x.png';
  }
  
  // 跳转到扫码
  void goToScanner() {
    Get.toNamed('/scanner');
  }

  /// 扫码登录电脑端：打开扫码页 → 识别 pcLogin 二维码 → 标记已扫码 → 确认后登录 PC
  Future<void> goScanLogin() async {
    final raw = await Get.toNamed('/scanner');
    if (raw == null || raw is! String) return;

    Map<String, dynamic> data;
    try {
      data = jsonDecode(raw);
    } catch (_) {
      _showTip('非登录二维码');
      return;
    }

    if (data['type'] != 'pcLogin') {
      _showTip('非登录二维码');
      return;
    }
    final ticket = data['ticket']?.toString();
    if (ticket == null || ticket.isEmpty) {
      _showTip('二维码无效');
      return;
    }

    // 标记已扫码，让 PC 端显示「已扫码，请在手机上确认」
    try {
      await QrLoginApi.scan(ticket);
    } catch (e) {
      _showTip('扫码失败：$e');
      return;
    }

    // 弹确认框
    Get.defaultDialog(
      title: '扫码登录',
      middleText: '确认登录到电脑端？',
      textConfirm: '确认登录',
      textCancel: '取消',
      confirmTextColor: Colors.white,
      onConfirm: () => _confirmLogin(ticket),
    );
  }

  Future<void> _confirmLogin(String ticket) async {
    Get.back(); // 先关掉确认框
    try {
      await QrLoginApi.confirm(ticket);
      _showTip('已登录电脑端');
    } catch (e) {
      _showTip('登录失败：$e');
    }
  }

  void _showTip(String msg) {
    Get.snackbar(
      '提示',
      msg,
      backgroundColor: Colors.blue,
      colorText: Colors.white,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  // 跳转到用户信息
  void goToUserInfo() {
    Get.toNamed('/user/info');
  }
  
  // 跳转到用户码
  void goToUserCode() {
    Get.toNamed('/user/code');
  }
  
  // 跳转到设置
  void goToSetting() {
    Get.toNamed('/user/setting');
  }
  
  // 跳转到组织
  void goToOrganization() {
    // 实现组织跳转逻辑
    Get.snackbar('提示', '组织功能开发中');
  }
  
  // 退出登录
  void logout() {
    // 实现退出登录逻辑
    Get.defaultDialog(
      title: '提示',
      middleText: '确定要退出登录吗？',
      textConfirm: '确定',
      textCancel: '取消',
      onConfirm: () {
        // 清除用户信息
        Global().userName = '';
        // 跳转到登录页
        Get.offAllNamed('/login');
      },
    );
  }
}