import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:path_provider/path_provider.dart';
class Webapp extends StatefulWidget {
  const Webapp({super.key, url});
  @override
  State<Webapp> createState() => _WebappState();
}

class _WebappState extends State<Webapp> {
  late final WebViewController controller;
  double loadingProgress = 0;
  bool isLoading = true;
  bool isDir = false;


  @override
  void initState() {
    super.initState();
    setCtrl();
  }


  void setCtrl() async {
    // 初始化WebViewController
    final directory = await getApplicationDocumentsDirectory();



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
            controller.runJavaScript(
                "receiveFromFlutter('页面加载完成！欢迎使用WebView 4.13.0');"
            );
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('Web资源错误: ${error.description}');
          },
        ),
      )
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (JavaScriptMessage message) {
          // 接收来自HTML的消息
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('📩 收到HTML消息: ${message.message}'),
              duration: const Duration(seconds: 2),
            ),
          );
        },
      )
    // ..loadRequest(Uri.parse(directory.path + '/extracted/index.html')); //远程
    //   ..loadFlutterAsset(directory.path + '/extracted/index.html'); // 静态资源
    ..loadFile('${directory.path}/extracted/index.html'); // 下载解决的内容
      setState(() {
        isDir = true;
      });

  }

  // 向HTML发送消息
  void sendMessageToHtml(String message) {
    controller.runJavaScript(
        "receiveFromFlutter('$message');"
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebView 4.13.0 - 本地HTML'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              controller.reload();
            },
          ),
          // 更多操作
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'send_hello':
                  sendMessageToHtml('👋 你好来自Flutter！');
                  break;
                case 'get_time':
                  controller.runJavaScript("getCurrentTime();");
                  break;
                case 'clear_message':
                  controller.runJavaScript(
                      "document.getElementById('message').innerHTML = '';"
                  );
                  break;
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'send_hello',
                child: Text('发送问候'),
              ),
              const PopupMenuItem(
                value: 'get_time',
                child: Text('获取时间'),
              ),
              const PopupMenuItem(
                value: 'clear_message',
                child: Text('清空消息'),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          isDir ? WebViewWidget(controller: controller) : Text(''),

          // 加载进度条
          if (isLoading)
            LinearProgressIndicator(
              value: loadingProgress,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(Colors.deepPurple),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          sendMessageToHtml('🎯 这是通过FAB发送的消息');
        },
        backgroundColor: Colors.deepPurple,
        child: const Icon(Icons.send, color: Colors.white),
      ),
    );
  }
}