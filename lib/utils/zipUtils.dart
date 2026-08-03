import 'dart:convert';
import 'package:universal_io/io.dart';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

class ZipUtils {
  /// 将 Base64 字符串解码为 ZIP 文件并保存到临时目录
  static Future<File> base64ToZipFile(String base64String, {String? fileName}) async {
    try {
      // 解码 Base64 字符串
      Uint8List bytes = base64.decode(base64String);

      // 获取临时目录
      Directory tempDir = await getTemporaryDirectory();
      String zipFileName = fileName ?? 'temp_${DateTime.now().millisecondsSinceEpoch}.zip';
      String zipPath = '${tempDir.path}/$zipFileName';

      // 写入 ZIP 文件
      File zipFile = File(zipPath);
      await zipFile.writeAsBytes(bytes);

      return zipFile;
    } catch (e) {
      print('Base64 转 ZIP 文件失败: $e');
      throw Exception('无法将 Base64 字符串转换为 ZIP 文件');
    }
  }

  /// 解压 ZIP 文件到指定目录:cite[2]:cite[3]
  static Future<void> extractZipFile(File zipFile, {String? targetDirectory}) async {
    try {
      // 读取 ZIP 文件字节
      List<int> bytes = await zipFile.readAsBytes();

      // 解码 ZIP 文件
      Archive archive = ZipDecoder().decodeBytes(bytes);

      // 确定目标目录
      Directory targetDir;
      if (targetDirectory != null) {
        targetDir = Directory(targetDirectory);
      } else {
        targetDir = await getApplicationDocumentsDirectory();
      }

      // 确保目标目录存在
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      // 解压文件到目标目录:cite[2]:cite[3]
      for (ArchiveFile file in archive) {
        String filePath = '${targetDir.path}/${file.name}';

        if (file.isFile) {
          // 确保父目录存在
          File outputFile = File(filePath);
          Directory parentDir = outputFile.parent;
          if (!await parentDir.exists()) {
            await parentDir.create(recursive: true);
          }

          // 写入文件内容
          List<int> data = file.content as List<int>;
          await outputFile.writeAsBytes(data);
        } else {
          // 创建目录
          Directory dir = Directory(filePath);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
        }
      }

      print('ZIP 文件解压成功到: ${targetDir.path}');
    } catch (e) {
      print('解压 ZIP 文件失败: $e');
      throw Exception('无法解压 ZIP 文件');
    }
  }

  /// 直接解压 Base64 字符串到指定目录
  static Future<String> extractBase64Zip(String base64String, String name) async {
    try {
      File zipFile = await base64ToZipFile(base64String.replaceAll('data:;base64,', ''));
      final directory = await getApplicationDocumentsDirectory();


      final appDir = Directory('${directory.path}/app');
      if (!await appDir.exists()) {
        await appDir.create();
      }
      // 创建解压目录
      final extractDir = Directory('${directory.path}/app/$name');
      if (await extractDir.exists()) {
        await extractDir.delete(recursive: true);
      }
      await extractDir.create();
      await extractZipFile(zipFile, targetDirectory: '${directory.path}/app/$name');
      // 清理临时文件
      await zipFile.delete();
      return '${directory.path}/app/$name';
    } catch (e) {
      print('直接解压 Base64 ZIP 失败: $e');
      throw Exception('无法解压 Base64 ZIP 字符串');
    }
  }
}