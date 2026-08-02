import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:itv/global/global.dart';
import 'package:itv/utils/edit_html.dart';
import 'package:get/get.dart';
class Webapp extends StatefulWidget {
  final int id;
  const Webapp({
    super.key,
    required this.id,
  });
  @override
  State<Webapp> createState() => _WebappState();
}

class _WebappState extends State<Webapp> {
  late final WebViewController controller;
  double loadingProgress = 0;
  bool isLoading = true;
  bool isDir = false;
  int _id = 0;
  bool isInit = true;
  AppSql db = AppSql();

  @override
  void initState() {
    super.initState();
    final mapArgs = Get.parameters as Map;
    _id = int.parse(mapArgs['id']);
    setCtrl();
  }

  void setCtrl() async {
    // 初始化WebViewController
    final directory = await getApplicationDocumentsDirectory();
    final Map<String, dynamic>? item = await db.getModuleById(_id);
    if(item == null) {
      return;
    }
    await EditHtml.saveDocJs('${directory.path}/app/APP.js');
    await EditHtml.injectAfterTitle('${directory.path}/app/${item['ID']}/${item['PACKAGE_NAME'].split('#')[0]}', '${directory.path}/app/APP.js');

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted) 
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            setState(() {
              loadingProgress = progress / 100;
              isLoading = progress < 100;
            });
          },
          onPageStarted: (String url) {
            setState(() {
              isLoading = true;
            });

          },
          onPageFinished: (String url) {
            setState(() {
              isLoading = false;
            });


            // 页面加载完成后注入一些初始数据

          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('Web资源错误: ${error.description}');
          },
        ),
      )
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (JavaScriptMessage message) async {
          if (message.message == 'finish') {
            Get.back();
          } 

          if (message.message == 'scan') {
            var res = await Get.toNamed('/scanner');
            print('scanwebresult');
            print('scanwebresult:$res');
            sendScanResult(res as String);

          }
        },
      )
    // ..loadRequest(Uri.parse(directory.path + '/extracted/index.html')); //远程
    //   ..loadFlutterAsset(directory.path + '/extracted/index.html'); // 静态资源
      ..loadFile(
        '${directory.path}/app/${item['ID']}/${item['PACKAGE_NAME'].split('#')[0]}',
      ); // 下载解决的内容
    setState(() {
      isDir = true;
    });
  }

  // 向HTML发送消息
  void sendMessageToHtml(String message) {
    controller.runJavaScript("receiveFromFlutter('$message');");
  }
  void sendScanResult(String message) {
    controller.runJavaScript("actionQrCodeData('$message');");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // 顶部状态栏区域的颜色
          Container(
            color: Colors.blue, // 顶部状态栏背景色
            height: MediaQuery.of(context).padding.top,
          ),
          // 中间安全区域内容
          Expanded(
            child: Stack(
              children: [
                isDir ? WebViewWidget(controller: controller) : Text(''),
                // 加载进度条
                if (isLoading)
                  LinearProgressIndicator(
                    value: loadingProgress,
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.deepPurple,
                    ),
                  ),
              ],
            ),
          ),
          // 底部导航栏区域的颜色
          Container(
            color: Colors.white, // 底部导航栏背景色
            height: MediaQuery.of(context).padding.bottom,
          ),
        ],
      ),
    );
  }
}
