```dart
// 在main.dart中初始化
class WebSocketBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<WebSocketService>(WebSocketService(), permanent: true);
  }
}

// 使用示例
// 在任意Controller中：
class ChatController extends GetxController {
  final WebSocketService webSocketService = Get.find<WebSocketService>();

  @override
  void onInit() {
    super.onInit();

    // 监听消息
    webSocketService.onMessage((data) {
      // 处理消息
    });

    // 监听在线用户
    ever(webSocketService.onLineUserList, (List<UserDetailItem> users) {
      // 更新UI
    });

    // 监听连接状态
    ever(webSocketService.isConnected, (bool connected) {
      // 处理连接状态变化
    });
  }
}

```