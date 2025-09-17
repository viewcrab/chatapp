import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';

class SavePower {
  /// 检查并请求存储权限（适配 Android 13+ 和旧版本）
  static Future<bool> requestStoragePermission() async {
    // 检查平台和版本，确定需要请求的权限
    final List<Permission> permissions = [];

    if (await _isAndroid13OrHigher()) {
      // Android 13+ 需要使用更具体的媒体权限
      permissions.addAll([
        Permission.photos,
        Permission.storage,
        Permission.camera,
      ]);
    } else {
      // 旧版本 Android 使用存储权限
      permissions.add(Permission.storage);
      permissions.add(Permission.camera);
      permissions.add(Permission.photos);
    }

    // 检查权限状态
    final Map<Permission, PermissionStatus> statuses = await permissions.request();

    // 验证所有请求的权限是否都已授予
    bool allGranted = true;
    for (final status in statuses.values) {
      if (!status.isGranted) {
        allGranted = false;
        break;
      }
    }

    // 如果有任何权限被永久拒绝，引导用户去设置
    if (!allGranted) {
      for (final permission in permissions) {
        if (await permission.isPermanentlyDenied) {
          await openAppSettings();
          return false;
        }
      }
    }

    return true;
  }

  /// 检查是否为 Android 13 或更高版本
  static Future<bool> _isAndroid13OrHigher() async {
    final deviceInfo = DeviceInfoPlugin();
    final androidInfo = await deviceInfo.androidInfo;
    return androidInfo.version.sdkInt >= 33;
  }

  /// 单独检查某个权限状态
  static Future<bool> checkSpecificPermission(Permission permission) async {
    final status = await permission.status;
    return status.isGranted;
  }

  static Future<String> downloadZip(String url) async {
    print(url);
    try {
      bool success = await requestStoragePermission();
      print('權限');
      print(success);
      if(!success) return "";

      print('成功');
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        // 获取应用文档目录
        final directory = await getApplicationDocumentsDirectory();
        final zipPath = '${directory.path}/miniapp.zip';

        // 保存ZIP文件
        final File zipFile = File(zipPath);
        await zipFile.writeAsBytes(response.bodyBytes);
        // 解压ZIP文件
        return await extractZip(zipFile, directory.path);
      }
    } catch (e) {
      print('失败');
      print(e);
    }
    return "";
  }

  static Future<String> extractZip(File zipFile, String extractPath) async {
    try {
      // 读取ZIP文件字节
      final bytes = await zipFile.readAsBytes();

      // 解码ZIP文件
      final archive = ZipDecoder().decodeBytes(bytes);

      // 创建解压目录
      final extractDir = Directory('$extractPath/extracted');
      if (await extractDir.exists()) {
        await extractDir.delete(recursive: true);
      }
      await extractDir.create();

      // 解压所有文件
      for (final file in archive) {
        if (file.isFile) {
          final data = file.content as List<int>;
          final filePath = '$extractPath/extracted/${file.name}';
          print(filePath);
          await File(filePath)
            ..create(recursive: true)
            ..writeAsBytes(data);
        }
      }
      return '$extractPath/extracted';
    } catch (e) {
      throw Exception('解压失败: $e');
    }
  }
}