// lib/utils/toast_utils.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ToastUtils {
  // 显示错误
  static void showError(String message) {
    Get.snackbar(
      '错误',
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.redAccent,
      colorText: Colors.white,
      duration: Duration(seconds: 2),
      margin: EdgeInsets.all(20),
      borderRadius: 8,
      barBlur: 10,
      isDismissible: true,
      forwardAnimationCurve: Curves.easeOut,
      reverseAnimationCurve: Curves.easeIn,
    );
  }

  // 显示成功
  static void showSuccess(String message) {
    Get.snackbar(
      '成功',
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.green,
      colorText: Colors.white,
      duration: Duration(seconds: 2),
      margin: EdgeInsets.all(20),
      borderRadius: 8,
      barBlur: 10,
      isDismissible: true,
    );
  }

  // 显示信息
  static void showInfo(String message) {
    Get.snackbar(
      '提示',
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.blue,
      colorText: Colors.white,
      duration: Duration(seconds: 2),
      margin: EdgeInsets.all(20),
      borderRadius: 8,
      barBlur: 10,
      isDismissible: true,
    );
  }

  // 自定义
  static void showCustom({
    required String title,
    required String message,
    Color backgroundColor = Colors.black87,
    Color textColor = Colors.white,
    int duration = 2,
  }) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.TOP,
      backgroundColor: backgroundColor,
      colorText: textColor,
      duration: Duration(seconds: duration),
      margin: EdgeInsets.all(20),
      borderRadius: 8,
      barBlur: 10,
      isDismissible: true,
    );
  }
}