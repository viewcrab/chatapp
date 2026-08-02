// controllers/my_app_controller.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:itv/api/app_nestjs.api.dart';
import 'package:itv/http/http.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:itv/utils/zipUtils.dart';

/// MyApp 控制器（重构后对接 NestJS 应用管理模块）
///
/// - favorites：用户添加的常用应用（存本地数据库 favorite_app 表）
/// - allApps：全部应用（实时从 NestJS 拉取）
/// - 添加到常用时不下载，点击常用应用时才检查版本并下载/打开
class MyAppController extends GetxController {
  // 响应式数据
  final RxList<Map<String, dynamic>> favorites = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> allApps = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  // 每个应用打开时的 loading 状态（按 appId 索引）
  final RxMap<String, bool> loadingAppIds = <String, bool>{}.obs;

  final AppSql db = AppSql();

  // 单例访问
  static MyAppController get to => Get.find();

  @override
  void onInit() {
    super.onInit();
    // 延迟到下一帧加载，避免在 build 阶段修改 Rx 触发 "setState during build"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshData();
    });
  }

  /// 刷新：先加载本地常用，再拉取 NestJS 全部应用
  Future<void> refreshData() async {
    await loadFavorites();
    await loadAllApps();
  }

  /// 加载本地常用应用
  Future<void> loadFavorites() async {
    final list = await db.getFavorites();
    favorites.value = list;
  }

  /// 从 NestJS 拉取全部应用
  Future<void> loadAllApps() async {
    isLoading.value = true;
    try {
      final res = await AppNestjsApi.getAppList(pageSize: 100);
      final list = res['list'];
      allApps.value = (list is List)
          ? list.cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];
    } catch (e) {
      debugPrint('loadAllApps 失败: $e');
      _toast('加载应用列表失败: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// 判断某应用是否已添加到常用
  bool isFavorite(String appId) {
    return favorites.any((e) => e['app_id'].toString() == appId);
  }

  /// 添加到常用（不下载，仅存元信息到本地数据库）
  Future<void> addToFavorites(Map<String, dynamic> app) async {
    try {
      final appId = app['id']?.toString() ?? '';
      if (appId.isEmpty) {
        _toast('应用 ID 为空，无法添加');
        return;
      }
      final latest = _asMap(app['latestVersion']);
      await db.insertFavorite({
        'app_id': appId,
        'app_code': app['appCode'],
        'app_name': app['appName'],
        'app_type': app['appType'],
        'icon_file_id': app['iconFileId'],
        'version': latest['version'] ?? '',
        'access_url': latest['accessUrl'],
        'package_file_id': latest['packageFileId'],
        'local_path': null,
      });
      await loadFavorites();
    } catch (e) {
      debugPrint('addToFavorites 失败: $e');
      _toast('添加失败: $e');
    }
  }

  /// 从常用移除（同时清理本地解压目录）
  Future<void> removeFromFavorites(String appId) async {
    try {
      final fav = await db.getFavoriteByAppId(appId);
      await db.deleteFavorite(appId);
      // 清理本地解压目录（zip 类型才有）
      final localPath = fav?['local_path']?.toString();
      if (localPath != null && localPath.isNotEmpty) {
        final dir = Directory(localPath);
        if (await dir.exists()) {
          try {
            await dir.delete(recursive: true);
          } catch (e) {
            debugPrint('清理本地目录失败: $e');
          }
        }
      }
      await loadFavorites();
    } catch (e) {
      debugPrint('removeFromFavorites 失败: $e');
      _toast('移除失败: $e');
    }
  }

  /// 打开应用：版本检查 → loading → 下载/打开 → 更新本地版本号
  Future<void> openApp(Map<String, dynamic> app) async {
    final appId = app['id'].toString();
    final appCode = (app['appCode']?.toString() ?? appId);
    final appName = app['appName']?.toString() ?? '应用';
    loadingAppIds[appId] = true;

    try {
      // 拉取最新详情（含 latestVersion）
      final detail = await AppNestjsApi.getAppDetail(appId);
      final latest = _asMap(detail['latestVersion']);
      if (latest.isEmpty) {
        _toast('该应用暂无可用版本');
        return;
      }
      final remoteVersion = latest['version']?.toString() ?? '';
      final accessUrl = latest['accessUrl']?.toString();
      final packageFileId = latest['packageFileId']?.toString();

      final localFav = await db.getFavoriteByAppId(appId);
      final localVersion = localFav?['version']?.toString();

      if (accessUrl != null && accessUrl.isNotEmpty) {
        // ===== url 类型 =====
        // 版本不同：更新本地版本号（url 类型无需下载，重新加载即刷新）
        if (localVersion != remoteVersion) {
          await db.updateFavoriteVersion(
            appId,
            remoteVersion,
            accessUrl: accessUrl,
          );
          await loadFavorites();
        }
        Get.toNamed('/webapp', arguments: {
          'type': 'url',
          'target': accessUrl,
          'appId': appId,
          'appName': appName,
        });
      } else if (packageFileId != null && packageFileId.isNotEmpty) {
        // ===== zip 类型 =====
        final docsDir = await getApplicationDocumentsDirectory();
        final localPath = '${docsDir.path}/app/$appCode';
        final indexFile = File('$localPath/index.html');

        if (localVersion == remoteVersion && await indexFile.exists()) {
          // 版本相同且已解压：直接打开
          Get.toNamed('/webapp', arguments: {
            'type': 'local',
            'target': indexFile.path,
            'appId': appId,
            'appName': appName,
          });
        } else {
          // 需要下载解压
          final zipUrl = AppNestjsApi.packageUrl(packageFileId);
          final tempDir = await getTemporaryDirectory();
          final zipFile =
              File('${tempDir.path}/${appCode}_$remoteVersion.zip');

          // 用全局 dio 下载（baseUrl 不影响绝对 url）
          await http.dio.download(zipUrl, zipFile.path);

          // 解压到 localPath（先清空旧目录）
          final extractDir = Directory(localPath);
          if (await extractDir.exists()) {
            await extractDir.delete(recursive: true);
          }
          await extractDir.create(recursive: true);
          await ZipUtils.extractZipFile(zipFile, targetDirectory: localPath);
          await zipFile.delete(); // 清理临时 zip

          // 更新本地版本号 + localPath
          await db.updateFavoriteVersion(
            appId,
            remoteVersion,
            packageFileId: packageFileId,
            localPath: localPath,
          );
          await loadFavorites();

          // 检查 index.html 是否存在
          if (await indexFile.exists()) {
            Get.toNamed('/webapp', arguments: {
              'type': 'local',
              'target': indexFile.path,
              'appId': appId,
              'appName': appName,
            });
          } else {
            _toast('应用包内未找到 index.html');
          }
        }
      } else {
        _toast('该版本未配置访问地址或包文件');
      }
    } catch (e) {
      debugPrint('openApp 失败: $e');
      _toast('打开失败: $e');
    } finally {
      loadingAppIds[appId] = false;
    }
  }

  /// 拼接图标 url（perm-stream 不校验 JWT，可直接 Image.network）
  String iconUrl(String? iconFileId) => AppNestjsApi.iconUrl(iconFileId);

  /// 工具：安全转为 Map
  Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return v.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  void _toast(String msg) {
    Get.snackbar('提示', msg,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2));
  }

  // ===================== 兼容旧接口（保留，避免其他引用报错） =====================
  // 旧 MyAppView 使用 scrollController，保留以兼容历史引用
  final ScrollController scrollController = ScrollController();

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }
}
