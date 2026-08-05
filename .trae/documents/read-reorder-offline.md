# 消息已读 + 实时置顶最近会话 + 退出离线通知

## Context

当前聊天系统存在 4 个缺失：
1. **已读标记缺失**：用户看到消息后不会标记已读，未读数永远不清零。后端 `markAsRead` 方法逻辑混乱（参数名叫 sender 但当 messageId 用），WebSocket 接口只支持单条。
2. **最近会话不实时更新**：Flutter 的 MessageUserController 不监听 WebSocket 新消息；PC 的 RecentConversationList 也不监听。收/发消息后最近会话列表不变化，必须手动刷新。
3. **退出不离线**：Flutter App 退出时不断开 WebSocket、不发 CLEAR_USER_INFO；PC 关闭页面时也不处理。导致其他用户看到的在线状态不及时更新（要等后端心跳超时）。
4. 后端 `handleDisconnect` 已自动处理断开时的在线状态移除+广播，所以只要确保两端退出时主动断开 WebSocket 即可。

---

## 改动 1：已读标记（后端 + Flutter + PC）

### 后端

**修复 [message.service.ts:165](file:///d:/project/nestjs-api/src/modules/websocket/services/message.service.ts#L165) `markAsRead`**：
现有方法参数混乱（`sender` 参数名当 messageId 用）。重构为清晰的批量标记：
```ts
async markConversationRead(userId: string, peerId: string): Promise<void> {
  // 遍历 64 张分片表，标记 userId 与 peerId 之间所有 receiver=userId 且未读的消息
  for (let i = 0; i < CHAT_TABLE_COUNT; i++) {
    const tableName = `chat_messages_${i}`;
    await this.dataSource.query(
      `UPDATE \`${tableName}\` SET isRead = 1 WHERE sender = ? AND receiver = ? AND isRead = 0`,
      [peerId, userId],
    ).catch(...);
  }
}
```
保留原 `markAsRead` 方法不变（避免破坏已有调用）。

**[chat.controller.ts](file:///d:/project/nestjs-api/src/modules/websocket/chat.controller.ts) 加 REST 接口**：
```ts
@Post('/mark-read')
async markRead(@Body() dto: { peerId: string }, @Req() req: ReqContext) {
  await this.messageService.markConversationRead(req.user.id, dto.peerId);
  return { success: true };
}
```

### Flutter

**[chat_controller.dart](file:///d:/project/flutter-app/lib/pages/chat/chat_controller.dart) onInit 时标记已读**：
进入聊天页 = 看到了所有消息，批量标记该 peer 的未读为已读。
```dart
// onInit 末尾，_loadHistoryIfNeeded() 之后
_markConversationRead();
```
```dart
Future<void> _markConversationRead() async {
  try {
    await http.post('/api/chat/mark-read', data: {'peerId': peerUserId});
  } catch (e) {
    debugPrint('[Chat] 标记已读失败: $e');
  }
}
```

**收到新消息时**（`_handleIncomingChat`）：如果正在当前聊天页，立即标记已读（已在 onInit 标记过，但新消息需要再标一次）。在 `_handleIncomingChat` 末尾加 `_markConversationRead()`。

### PC

**[useChatSession.ts](file:///d:/project/vite-react-admin/src/components/chat/hooks/useChatSession.ts) `switchUser` 时标记已读**：
```ts
// switchUser 里，加载历史后
websocketService.markRead(targetUser.id); // 或调 REST
```
在 `switchUser` 成功加载历史后调 `POST /api/chat/mark-read`。

**[chat.api.ts](file:///d:/project/vite-react-admin/src/api/chat.api.ts) 加 markRead 方法**：
```ts
export function markConversationRead(peerId: string) {
  return request({ url: '/api/chat/mark-read', method: 'post', data: { peerId } });
}
```

---

## 改动 2+3：收发消息实时置顶最近会话（Flutter + PC）

### Flutter

**[message_user_controller.dart](file:///d:/project/flutter-app/lib/pages/home/components/message_user_controller.dart) 监听 WebSocket**：

在 `onInit` 里注册 WebSocket 消息监听：
```dart
_wsListenerUnsub = webSocketService.onMessage((data) {
  if (data is! Map) return;
  final type = data['type']?.toString();
  if (type == 'CHAT_MESSAGE' || type == 'CHAT_MESSAGE_SUCCESS') {
    _upsertConversation(data, isSelf: type == 'CHAT_MESSAGE_SUCCESS');
  }
});
```

`_upsertConversation` 逻辑：
- 从 data 取 sender/receiver，算出 peerId（非自己的那个）
- 在 sortedUsers 里找该 peer：
  - 找到 → 更新 lastContent/lastTime，移到列表第一位
  - 没找到 → 构造新 UserItem 插入第一位
- 如果是对方发来的（CHAT_MESSAGE 且 sender != me）→ unread + 1
- 如果是自己发的（CHAT_MESSAGE_SUCCESS）→ unread 不变

在 `onClose` 里取消监听。

### PC

**[RecentConversationList.tsx](file:///d:/project/vite-react-admin/src/components/chat/RecentConversationList.tsx) 监听 WebSocket**：

```tsx
useEffect(() => {
  const unsubscribe = websocketService.onMessage((data: any) => {
    if (data.type !== 'CHAT_MESSAGE' && data.type !== 'CHAT_MESSAGE_SUCCESS') return;
    setList(prev => upsertConversation(prev, data));
  });
  return () => unsubscribe();
}, []);
```

`upsertConversation` 逻辑同 Flutter：找到则更新+置顶，没找到则插入第一位。对方消息 unread+1。

---

## 改动 4：退出时发离线通知（Flutter + PC）

### 后端

**已有 `handleDisconnect`** ([websocket.gateway.ts:123](file:///d:/project/nestjs-api/src/modules/websocket/websocket.gateway.ts#L123)) 自动处理：断开时移除 onlineUsers + 广播。无需改后端。

但补一个保险：`handleClearUserInfo` ([websocket.gateway.ts:383](file:///d:/project/nestjs-api/src/modules/websocket/websocket.gateway.ts#L383)) 已经处理 CLEAR_USER_INFO 消息（移除在线状态+广播）。前端退出时发这个消息即可。

### Flutter

**[home_controller.dart](file:///d:/project/flutter-app/lib/pages/home/home_controller.dart) 加 App 生命周期监听**：

```dart
class HomeController extends GetxController with GetTickerProviderStateMixin, WidgetsBindingObserver {
  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    ...
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // App 进入后台或退出：发离线通知 + 断开 WebSocket
      Get.find<WebSocketService>().clearUserInfo();
      Get.find<WebSocketService>().close();
    } else if (state == AppLifecycleState.resumed) {
      // App 恢复前台：重连 WebSocket
      Get.find<WebSocketService>().connect();
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    Get.find<WebSocketService>().clearUserInfo();
    Get.find<WebSocketService>().close();
    super.onClose();
  }
}
```

### PC

**[utils/websocket.ts](file:///d:/project/vite-react-admin/src/utils/websocket.ts) 加 beforeunload 钩子**：

在 websocketService 单例初始化时注册：
```ts
if (typeof window !== 'undefined') {
  window.addEventListener('beforeunload', () => {
    websocketService.send('message', { type: 'CLEAR_USER_INFO' });
    websocketService.disconnect();
  });
}
```

同时在**登出逻辑**里也调 `clearUserInfo + disconnect`（如果有登出按钮）。

---

## 验证步骤

### 已读标记
1. 用户 A 给用户 B 发 3 条消息
2. 用户 B 打开聊天页 → 后端调 mark-read → B 的未读数清零
3. B 返回消息 tab → 最近会话列表里 A 的未读红点消失

### 实时置顶
1. 用户 B 在消息 tab（不在聊天页）
2. 用户 A 给 B 发一条消息
3. B 的消息 tab 列表里 A 立即置顶到第一位，显示最新消息预览，未读 +1
4. B 给 A 发一条消息 → A 的列表里 B 立即置顶

### 退出离线
1. 用户 A 和 B 都在线
2. A 关闭 Flutter App（或 PC 关闭页面）
3. B 的在线用户列表里 A 立即变为离线（不需要等心跳超时）
