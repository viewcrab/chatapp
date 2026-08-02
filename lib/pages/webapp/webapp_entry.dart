// lib/pages/webapp/webapp_entry.dart
import 'package:get/get.dart';
import 'micro_app_manager.dart';

/// 打开微应用的统一入口（防重复 push host）
///
/// - 若 MicroAppHost 已挂载（hostMounted=true）：直接 manager.open() 切换/新建 instance，
///   不再 push 新 host（避免双 host 叠加）。
/// - 否则：Get.toNamed('/webapp')，由 host 的 initState 读取 arguments 调 open。
///
/// 所有调用方都应使用本函数，不要直接 Get.toNamed('/webapp')。
void openWebapp(String appId, String appName) {
  if (Get.isRegistered<MicroAppManager>() &&
      Get.find<MicroAppManager>().hostMounted) {
    // host 已在栈顶，直接切换/新建 instance
    Get.find<MicroAppManager>().open(appId, appName);
  } else {
    Get.toNamed('/webapp', arguments: {'appId': appId, 'appName': appName});
  }
}
