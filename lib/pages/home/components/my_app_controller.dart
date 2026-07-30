// controllers/my_app_controller.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';

class MyAppController extends GetxController {
  // 响应式数据
  var items = <Map<String, dynamic>>[].obs;
  var isLoading = false.obs;
  var hasMore = true.obs;

  final AppSql db = AppSql();
  final ScrollController scrollController = ScrollController();
  late bool version;

  // 单例模式
  static MyAppController get to => Get.find();

  @override
  void onInit() {
    super.onInit();
    version = Get.arguments?['version'] ?? false;
    refreshData();
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }

  // 刷新数据
  Future<void> refreshData() async {
    isLoading.value = true;

    final Map<String, dynamic> DICT = {}; // 所有应用索引
    final Map<String, dynamic> TYPEDICT = {}; //类型索引
    final List<Map<String, dynamic>> sqlres = await db.getAllModules();

    if (sqlres.isEmpty) {
      isLoading.value = false;
      return;
    }

    final res = await AppApi.getAppList(
      account: Global().userCode,
      orgId: Global().orgId,
    );

    if (res['success']) {
      res['data'].cast<Map<String, dynamic>>().forEach((
        Map<String, dynamic> item,
      ) {
        DICT[item['ID'].toString()] = item;
      });
    }

    if (sqlres.isEmpty) {
      isLoading.value = false;
      return;
    }

    final List<Map<String, dynamic>> result = categorizeByParentModule(
      sqlres,
      DICT,
    );

    items.value = result;
    isLoading.value = false;
  }

  // 下载应用
  Future<void> downApp(int index) async {
    items[index]['_isLoading'] = true;
    items.refresh(); // 刷新列表

    final res = await AppApi.getApp(ID: items[index]['ID']);

    if (res['success']) {
      final zip = await ZipUtils.extractBase64Zip(
        res['data']['FILE_BODY'],
        items[index]['ID'].toString(),
      );

      final sqlres = await db.insertModule(items[index]);
    }

    items[index]['_isLoading'] = false;
    items[index]['_type'] = 'open';
    items.refresh();
  }

  // 删除应用
  Future<void> deleteApp(int parentIndex, int subIndex) async {
    await db.deleteModule(items[parentIndex]['CHILDREN'][subIndex]["ID"]);

    if (items[parentIndex]['CHILDREN'].length == 1) {
      items.removeAt(parentIndex);
    } else {
      items[parentIndex]['CHILDREN'].removeAt(subIndex);
      items.refresh();
    }
  }

  // 分类方法
  List<Map<String, dynamic>> categorizeByParentModule(
    List<Map<String, dynamic>> data,
    Map<String, dynamic> dict,
  ) {
    Map<String, List<Map<String, dynamic>>> categorizedMap = {};

    if (data.isEmpty) {
      return data;
    }

    data.forEach((item) {
      String parentModuleName = item['PARENT_MODULE_NAME'] ?? '未分类';

      if (!categorizedMap.containsKey(parentModuleName)) {
        categorizedMap[parentModuleName] = [];
      }

      Map<String, dynamic> mutableMap = Map.from(item);
      mutableMap['FILE_IMAGE'] = dict[item['ID'].toString()]['FILE_IMAGE'];
      categorizedMap[parentModuleName]!.add(mutableMap);
    });

    List<Map<String, dynamic>> result = [];
    categorizedMap.forEach((key, value) {
      result.add({'PARENT_MODULE_NAME': key, 'CHILDREN': value});
    });

    return result;
  }

  // 处理菜单点击
  void handleMenuAction(String result, int parentIndex, int subIndex) {
    if (result == 'open') {
      Get.toNamed(
        '/webapp/${items[parentIndex]['CHILDREN'][subIndex]["ID"].toString()}',
      );
    }

    if (result == 'delete') {
      deleteApp(parentIndex, subIndex);
    }
  }
}
