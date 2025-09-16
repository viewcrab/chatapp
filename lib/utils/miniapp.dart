import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:open_file/open_file.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';

class ZipDownloader extends StatefulWidget {
  @override
  _ZipDownloaderState createState() => _ZipDownloaderState();
}

class _ZipDownloaderState extends State<ZipDownloader> {
  String _status = '准备下载';
  String _downloadPath = '';
  bool _isDownloading = false;

  // 请求存储权限
  Future<void> _requestPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.storage.request();
      if (status.isGranted) {
        _downloadAndExtractZip();
      } else {
        setState(() {
          _status = '存储权限被拒绝';
        });
      }
    } else {
      _downloadAndExtractZip();
    }
  }

  // 下载并解压ZIP文件
  Future<void> _downloadAndExtractZip() async {
    setState(() {
      _isDownloading = true;
      _status = '开始下载...';
    });

    try {
      // ZIP文件URL（替换为你的实际URL）
      const zipUrl = 'https://example.com/yourfile.zip';

      // 发送HTTP请求
      final response = await http.get(Uri.parse(zipUrl));

      if (response.statusCode == 200) {
        setState(() {
          _status = '下载完成，开始解压...';
        });

        // 获取应用文档目录
        final directory = await getApplicationDocumentsDirectory();
        final zipPath = '${directory.path}/downloaded_file.zip';

        // 保存ZIP文件
        final File zipFile = File(zipPath);
        await zipFile.writeAsBytes(response.bodyBytes);

        // 解压ZIP文件
        await _extractZip(zipFile, directory.path);

        setState(() {
          _status = '解压完成！';
          _isDownloading = false;
          _downloadPath = '${directory.path}/extracted';
        });
      } else {
        throw Exception('下载失败: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _status = '错误: $e';
        _isDownloading = false;
      });
    }
  }

  // 解压ZIP文件
  Future<void> _extractZip(File zipFile, String extractPath) async {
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
          await File(filePath)
            ..create(recursive: true)
            ..writeAsBytes(data);
        }
      }
    } catch (e) {
      throw Exception('解压失败: $e');
    }
  }

  // 打开解压后的文件
  Future<void> _openExtractedFiles() async {
    if (_downloadPath.isEmpty) return;

    final directory = Directory(_downloadPath);
    if (await directory.exists()) {
      // 列出所有文件
      final files = await directory.list().toList();

      // 如果有文件，打开第一个文件
      if (files.isNotEmpty) {
        for (final file in files) {
          if (file is File) {
            final result = await OpenFile.open(file.path);
            print('打开文件结果: $result');
            break;
          }
        }
      } else {
        setState(() {
          _status = '没有找到解压的文件';
        });
      }
    }
  }

  // 选择并打开特定文件
  Future<void> _pickAndOpenFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.any,
        initialDirectory: _downloadPath.isNotEmpty ? _downloadPath : null,
      );

      if (result != null && result.files.single.path != null) {
        await OpenFile.open(result.files.single.path!);
      }
    } catch (e) {
      print('打开文件错误: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ZIP下载和解压'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              _status,
              style: TextStyle(fontSize: 18),
            ),
            SizedBox(height: 20),
            if (_isDownloading)
              CircularProgressIndicator(),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isDownloading ? null : _requestPermission,
              child: Text('下载并解压ZIP'),
            ),
            SizedBox(height: 20),
            if (_downloadPath.isNotEmpty)
              ElevatedButton(
                onPressed: _openExtractedFiles,
                child: Text('打开解压的文件'),
              ),
            SizedBox(height: 10),
            if (_downloadPath.isNotEmpty)
              ElevatedButton(
                onPressed: _pickAndOpenFile,
                child: Text('选择并打开文件'),
              ),
          ],
        ),
      ),
    );
  }
}