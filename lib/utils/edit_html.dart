import 'package:universal_io/io.dart';
import 'package:path_provider/path_provider.dart';
import 'package:itv/global/global.dart';
import 'package:itv/config/config.dart';
class EditHtml {
  // 获取应用文档目录
  static Future<Directory> get appDocumentsDir async {
    return await getApplicationDocumentsDirectory();
  }

  // 读取HTML文件内容
  static Future<String> readHtmlFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsString();
      }
      throw Exception('文件不存在: $filePath');
    } catch (e) {
      throw Exception('读取文件失败: $e');
    }
  }

  static Future<String> fileIsExist(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsString();
      }
      throw Exception('文件不存在: $filePath');
    } catch (e) {
      throw Exception('读取文件失败: $e');
    }
  }

  // 保存HTML文件（覆盖原文件）
  static Future<void> saveHtmlFile(String filePath, String content) async {
    try {
      final file = File(filePath);
      await file.writeAsString(content);
    } catch (e) {
      throw Exception('保存文件失败: $e');
    }
  }

  static Future<void> saveDocJs(String filePath) async {

    final String content = '''
       window.APP = {
                  onFinish: function () {
                     Flutter.postMessage("finish");
                  },
                  setHeadTitle: function () {
                     console.log('setHeadTitle');
                  },
                  getToken: function () {
                    return '${Global().token}';
                  },
                  getAccessToken: function () {
                    return '${Global().token}';
                  },
                  getCurrentOrgId: function () {
                    return '${Global().orgId}';
                  },
                  getServerUrl: function () {
                    return '${CONFIG["apiUrl"]}';
                  },
                  getCurrentOrgName:function () {
                    return '${Global().orgName}';
                  },
                  getPersonId:function () {
                    return '${Global().userId}';
                  },
                  getUserCode:function () {
                    return '${Global().userCode}';
                  },
                  getUserName:function () {
                    return '${Global().userCode}';
                  },
                  getDisplayName:function () {
                    return '${Global().userName}';
                  },
                  getCurrentWorkcenterCode:function () { // 工作中心
                    return '工作中心';
                  },
                  getCurrentWorkcenterName: function() { // 工作中心， 暂不需要
                     return '工作中心';
                  },
                  getLanguage: function() {
                     return 'zh';
                  },
                  openQrCodeScan: function() {
                     Flutter.postMessage('scan');
                  }
                }
    ''';
    try {
      final file = File(filePath);
      await file.writeAsString(content);
    } catch (e) {
      throw Exception('保存文件失败: $e');
    }
  }

  // 创建默认HTML文件（如果不存在）
  static Future<String> createDefaultHtmlIfNotExists(String fileName) async {
    final dir = await appDocumentsDir;
    final filePath = '${dir.path}/$fileName';
    final file = File(filePath);

    if (!await file.exists()) {
      const defaultHtml = '''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>默认文档</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        h1 { color: #333; }
        .content { color: #666; }
    </style>
</head>
<body>
    <h1>欢迎使用HTML编辑器</h1>
    <div class="content">
        <p>这是初始内容，您可以随意修改。</p>
        <p>当前时间: <span id="current-time">2024-01-01</span></p>
    </div>
    <script>
        document.getElementById('current-time').textContent = new Date().toLocaleDateString();
    </script>
</body>
</html>
      ''';
      await file.writeAsString(defaultHtml);
    }

    return filePath;
  }

  static  Future<String> injectAfterTitle(String url, String app) async {
    final String html = await readHtmlFile(url);
    final contentToInject = '<script src="$app"></script>';
    
    print(html);
    // 查找 </title> 标签的位置（不区分大小写）
    final jsIndex = html.toLowerCase().indexOf(app.toLowerCase());
    if (jsIndex != -1) {
        return 'success';
    }
    final titleEndIndex = html.toLowerCase().indexOf('</title>');

    if (titleEndIndex == -1) {
      // 如果没有找到 </title> 标签，直接返回原内容
      return html;
    }

    // 计算实际插入位置（加上 </title> 标签的长度）
    final insertPosition = titleEndIndex + '</title>'.length;

    // 在指定位置插入内容
    final htmlText = html.substring(0, insertPosition) +
        contentToInject +
        html.substring(insertPosition);
    await saveHtmlFile(url, htmlText);
    return 'success';
  }


}