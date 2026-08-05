# 添加通讯录 Tab + 消息改为最近对话人（Flutter + PC + 后端）

## Context

当前两端的"消息"入口都是直接拉全量用户列表（在线优先排序），没有"最近聊过谁"的概念；通讯录功能完全缺失，用户想找特定人只能在消息列表里肉眼扫。

本次改动同时解决三件事：
1. **Flutter 端**：在主 tab 加一个"通讯录"，4 个 tab 顺序为 `消息 / 通讯录 / MyApp / 我的`。通讯录支持分页滚动加载、按 名称/账号/电话 搜索。
2. **PC 端**：在现有 ChatWindow 抽屉的左侧面板里加两个 tab —— `最近会话 / 通讯录`。
3. **消息 tab 数据源切换**：两端"消息/最近会话"列表由原来的"全量用户"改为"最近历史对话人"，新建后端聚合接口 `GET /api/chat/recent-conversations`，Flutter/PC 共用同一接口，保证跨端一致、换设备也能看到历史会话。

---

## 关键复用点（不重复造轮子）

| 能力 | 已有实现 | 路径 |
|---|---|---|
| 用户分页+搜索（userCode/name/mobile） | `GET /api/user/query` + `UserService.findAll` | [user.controller.ts:81](file:///d:/project/nestjs-api/src/modules/user/user.controller.ts#L81) / [user.service.ts:117](file:///d:/project/nestjs-api/src/modules/user/user.service.ts#L117) |
| Flutter UserApi.getUsers | 已封装分页+搜索 | [user.api.dart:5](file:///d:/project/flutter-app/lib/api/user.api.dart#L5) |
| PC getUsers | 已封装 | [user.api.ts:11](file:///d:/project/vite-react-admin/src/api/user.api.ts#L11) |
| Flutter UserItem 模型 + 列表项 UI | 已有 | [message_user_controller.dart:9](file:///d:/project/flutter-app/lib/pages/home/components/message_user_controller.dart#L9) / [tab_message.dart:69](file:///d:/project/flutter-app/lib/pages/home/components/tab_message.dart#L69) |
| 在线用户列表（补在线状态） | `WebSocketGatewayService.getOnlineUsers` | [websocket.gateway.ts:416](file:///d:/project/nestjs-api/src/modules/websocket/websocket.gateway.ts#L416) |
| 消息分片表工具 | `getTableNameByUserIds` + `CHAT_TABLE_COUNT=64` | [chat-session.util.ts](file:///d:/project/nestjs-api/src/modules/websocket/utils/chat-session.util.ts) |
| PC useChatSession 状态管理 | 已有 sessions/selectedUser 等 | [useChatSession.tsx:54](file:///d:/project/vite-react-admin/src/components/chat/hooks/useChatSession.tsx#L54) |

---

## 后端改动（nestjs-api）

### 0. 用户搜索接口加 keyword 参数（OR 匹配）

**问题**：现有 [user.service.ts:117-144](file:///d:/project/nestjs-api/src/modules/user/user.service.ts#L117) `findAll` 里 userCode/name/mobile 三个条件用 `qb.andWhere`，是 **AND** 关系。通讯录搜索期望"输入一个串命中任一字段"（OR），直接复用会让搜索框几乎查不到人。

**方案（最小侵入）**：在 `QueryUserDto` 和 `findAll` 加一个可选 `keyword` 参数，传了 `keyword` 就走 OR（三字段任一命中），传具体字段则保持原 AND 行为不变，**对现有 admin 后台调用零影响**。

```ts
// user.service.ts findAll 内，在 enabled 条件后追加：
if (keyword) {
  qb.andWhere(
    `(user.userCode LIKE :kw OR user.name LIKE :kw OR user.mobile LIKE :kw)`,
    { kw: `%${keyword}%` },
  );
}
// 原 if(userCode)/if(name)/if(mobile) 三块保持不变
```

`QueryUserDto` 加 `keyword?: string`，`user.controller.ts` 的 `@ApiQuery` 也加一项。

### 1. 新增"最近对话人"聚合方法
**文件**：[message.service.ts](file:///d:/project/nestjs-api/src/modules/websocket/services/message.service.ts)

新增 `getRecentConversations(userId, page, pageSize)`：
- 遍历 `chat_messages_0..63` 共 64 张分片表，对每张表执行：
  ```sql
  SELECT
    CASE WHEN sender = ? THEN receiver ELSE sender END AS peer_id,
    MAX(create_time) AS last_time,
    SUBSTRING_INDEX(GROUP_CONCAT(content ORDER BY create_time DESC), ',', 1) AS last_content,
    SUBSTRING_INDEX(GROUP_CONCAT(message_type ORDER BY create_time DESC), ',', 1) AS last_type,
    SUM(CASE WHEN receiver = ? AND is_read = 0 THEN 1 ELSE 0 END) AS unread
  FROM `chat_messages_N`
  WHERE sender = ? OR receiver = ?
  GROUP BY peer_id
  ```
- 合并 64 张表结果，按 `last_time DESC` 排序，内存分页（page/pageSize）。
- 收集 peer_id 集合，一次性 `userRepository.find({ where: In(peerIds) })` 补 name/avatar/mobile/userCode。
- 调 `WebSocketGatewayService.getOnlineUsers()` 标记在线状态。
- 返回结构：
  ```ts
  { list: ConversationItem[], total, page, pageSize }
  ```
  ConversationItem: `{ peerId, peerName, peerAvatar, peerMobile, peerUserCode, lastContent, lastMessageType, lastTime, unread, isOnline }`

**实现要点**：
- 不依赖 TypeORM Repository（分片表非实体映射），延续 `dataSource.query` 的写法，跟 `getChatHistory`/`getUnreadCount` 一致。
- 64 张表并发查询用 `Promise.all` 加速（参考 `getUnreadCount` 的循环写法但改成并发）。
- `GROUP_CONCAT` 默认长度上限 1024，最近一条 content 取 `SUBSTRING_INDEX` 即可，不需要长内容；若担心可加 `SET SESSION group_concat_max_len = 4096`。

### 2. 新增 REST Controller 暴露接口
**新文件**：`src/modules/websocket/chat.controller.ts`

```ts
@ApiTags('chat')
@Controller('api/chat')
@UseGuards(AuthGuard('jwt'))
export class ChatController {
  constructor(private readonly messageService: MessageService) {}

  @Get('recent-conversations')
  @ApiOperation({ summary: '最近对话人列表' })
  async recentConversations(
    @Query('page') page = 1,
    @Query('pageSize') pageSize = 20,
    @Req() req: ReqContext,
  ) {
    return this.messageService.getRecentConversations(req.user.id, +page, +pageSize);
  }
}
```

**修改**：[websocket.module.ts](file:///d:/project/nestjs-api/src/modules/websocket/websocket.module.ts) 注册 ChatController。

返回结构遵循项目 `{ data, code, message }` 包装习惯（由全局拦截器处理，controller 直接返回业务对象即可）。

---

## Flutter 端改动（flutter-app）

### 1. 新增通讯录 Tab
**新文件**：`lib/pages/home/components/tab_contacts.dart` + `contact_controller.dart`

`ContactController`（GetX）核心字段：
```dart
final RxList<UserItem> users = <UserItem>[].obs;
final RxBool isLoading = false.obs;
final RxBool hasMore = true.obs;
final RxString keyword = ''.obs;
int _page = 1;
final int _pageSize = 20;
ScrollController scrollController;  // 监听到底触发 loadMore
Timer? _debounce;  // 搜索防抖 300ms
```

关键方法：
- `fetchUsers({bool reset})`：调 `UserApi.getUsers(page, pageSize, userCode/name/mobile)`，reset=true 时重置 _page=1、清空 users。
- `loadMore()`：_page++，fetchUsers 追加；返回空或不足 pageSize 时 `hasMore=false`。
- `search(String kw)`：防抖 300ms 后调 `fetchUsers(reset: true)`。**单一关键字 kw 走后端新加的 `keyword` 参数**（OR 匹配 userCode/name/mobile 任一字段），前端 `UserApi.getUsers` 加一个可选 `keyword` 参数透传即可。
- `onInit` 注册 scrollController.listener，触发位置 `< 200px && !isLoading && hasMore` 时 loadMore。

`TabContacts` 视图：
- AppBar：标题 "通讯录"，下方一个 `TextField` 搜索框（圆角、左侧 SearchIcon、右侧 Clear 按钮）。
- Body：`ListView.builder` + `ScrollController`，复用 `tab_message.dart` 的 `_buildUserItem` 样式（提取为共享 widget 或直接 copy；项目里没有共享 widget 目录，先 copy 保持一致）。
- 列表底部根据状态显示：`加载中...` / `没有更多了` / `暂无数据`。
- 点击项 → `Get.toNamed('/chat', arguments: {...})`，复用 `MessageUserController.openChat` 路由。

### 2. 改造 MessageUserController（消息 tab 数据源切换）
**文件**：[message_user_controller.dart](file:///d:/project/flutter-app/lib/pages/home/components/message_user_controller.dart)

- 把 `fetchUsers()` 改为 `fetchRecentConversations()`，调新接口（新增 `ChatApi.getRecentConversations(page, pageSize)`）。
- `UserItem` 复用，但新增字段 `lastContent / lastTime / unread`（在 `UserItem` 上扩展可选字段，不影响通讯录使用）。
- 列表项 UI 调整：副标题由 `mobile ?? userCode` 改为 `lastContent`（消息预览），右侧追加未读小红点（`unread > 0` 时显示）。
- 在线状态：接口返回里已带 `isOnline`，无需再 ever(webSocketService.onLineUserList)。
- 删掉 `ever(webSocketService.onLineUserList)` 监听（数据源变了，本地不再需要重算排序），保留 `webSocketService` 引用以备实时新增会话用（后续可选）。

### 3. 新增 ChatApi
**新文件**：`lib/api/chat.api.dart`
```dart
class ChatApi {
  static Future<Map<String, dynamic>> getRecentConversations({
    int page = 1, int pageSize = 20,
  }) async {
    final r = await http.get('/api/chat/recent-conversations',
      queryParameters: {'page': page, 'pageSize': pageSize});
    return r.data;
  }
}
```

### 4. 改 HomeController：4 个 tab
**文件**：[home_controller.dart](file:///d:/project/flutter-app/lib/pages/home/components/home_controller.dart)

- `tabs` 数组从 3 项改 4 项，顺序：`message / contacts / myapp / my`：
  ```dart
  {'icon': 0xe98d, 'label': 'message', 'sum': 0},
  {'icon': 0xe6a3, 'label': 'contacts', 'sum': 0},   // 通讯录图标码
  {'icon': 0xe62c, 'label': 'myapp', 'sum': 0},
  {'icon': 0xe602, 'label': 'my', 'sum': 0},
  ```
- `TabController(length: 4, vsync: this)`。
- `getMessage()` 里 `tabs.value = [...]` 同步改为 4 项。

**文件**：[home_page.dart](file:///d:/project/flutter-app/lib/pages/home/home_page.dart)

- `TabBarView.children` 在 message 后插入 `TabContacts()`：
  ```dart
  const TabMessage(),
  const TabContacts(),     // 新增
  MyAppView(...),
  MyView(),
  ```

### 5. 国际化（如已启用）
检查 `lib/locales/zh_CN.dart` 等是否有 `'contacts'.tr` 键，没有则补 `contacts: '通讯录'`。`'message'.tr` 已有，无需动。

---

## PC 端改动（vite-react-admin）

### 1. 新增 chat API
**新文件**：`src/api/chat.api.ts`
```ts
export function getRecentConversations(params: { page: number; pageSize: number }) {
  return request({ url: '/api/chat/recent-conversations', method: 'get', params });
}
```

### 2. ChatWindow 左侧面板加 Tabs
**文件**：[ChatWindow.tsx](file:///d:/project/vite-react-admin/src/components/chat/ChatWindow.tsx)

抽屉左侧会话列表区改为 Antd `Tabs`：
```
<Tabs items={[
  { key: 'recent',  label: '最近会话', children: <RecentConversationList /> },
  { key: 'contacts', label: '通讯录',  children: <ContactList /> },
]} />
```

### 3. 新增 RecentConversationList 组件
**新文件**：`src/components/chat/RecentConversationList.tsx`
- `useEffect` 调 `getRecentConversations({page:1, pageSize:50})`，分页滚动加载更多（IntersectionObserver 或 onScroll）。
- 每项点击 → 调 `useChatSession` 的 selectUser/openSession，复用现有 ChatWindow 右侧聊天面板。
- 替换 useChatSession 中"本地维护 sessions"的初始化逻辑：抽屉打开时优先从后端拉，本地 sessions 作为缓存层（接口数据合并到 sessions）。

### 4. 新增 ContactList 组件
**新文件**：`src/components/chat/ContactList.tsx`
- 顶部 `Input.Search` 搜索框，输入触发防抖搜索（关键字下发到后端新加的 `keyword` 参数）。
- 列表用 Antd `List` + 滚动加载（`List` 的 `loadMore` 属性）。
- 调 `getUsers({ page, pageSize, keyword: kw })`。
- 每项点击 → 同样调 `useChatSession` 切换到该用户聊天。

### 5. useChatSession 适配
**文件**：[useChatSession.tsx](file:///d:/project/vite-react-admin/src/components/chat/hooks/useChatSession.tsx)
- 新增 `loadRecentConversations()`：调接口，把结果 merge 到 sessions（按 peerId 去重，保留 lastContent/lastTime/unread）。
- 抽屉打开时（ChatButton 点击 → visible=true）触发一次加载。
- 选中用户后 sendMessage/sendVoiceMessage 时本地 sessions 也要更新（沿用现有 handleNewMessage 逻辑）。

---

## 验证步骤

### 后端
1. `cd d:\project\nestjs-api && npm run start:dev`
2. 用 Postman/curl 带 JWT 调 `GET /api/chat/recent-conversations?page=1&pageSize=20`：
   - 跟另一用户先发几条消息（通过 WS 或 Flutter/PC 发），看返回 list 是否含该 peer、lastContent、lastTime、unread 正确。
   - 跟两个不同用户聊天，确认按 last_time DESC 排序。
   - 没有任何对话时返回 `{ list: [], total: 0, page: 1, pageSize: 20 }`。

### Flutter 端
1. `cd d:\project\flutter-app && flutter run -d <android-device>`
2. 底部 tab 看到 4 个：消息 / 通讯录 / MyApp / 我的，顺序正确。
3. **通讯录 tab**：
   - 默认加载 20 条用户，滚动到底再加载 20 条，无重复。
   - 搜索框输入"张"→ 列表过滤；输入手机号段→命中；输入账号→命中；清空→恢复全量。
   - 点用户 → 进入聊天页正常。
4. **消息 tab**：
   - 列表只显示有过对话的人，按最近时间倒序。
   - 副标题显示最近一条消息内容（文本/语音显示"[语音]"）。
   - 未读消息数显示红点。
   - 跟一个新用户聊天后返回，列表立即出现该会话。
5. `flutter analyze` 无报错。

### PC 端
1. `cd d:\project\vite-react-admin && pnpm dev`
2. 点击右下角 ChatButton → 抽屉打开，左侧面板看到两个 tab：最近会话 / 通讯录。
3. **最近会话**：列表显示最近聊过的人，跟 Flutter 端一致。
4. **通讯录**：搜索+滚动加载+点击进入聊天都正常。
5. 在 Flutter 发条消息，PC 抽屉的最近会话对应会话未读数 +1（WS 实时推送，沿用现有逻辑）。

---

## 风险与备注

- **64 张分片表全表扫描**：用户消息量大时，最近会话查询会慢。当前用 `sender=? OR receiver=?` 走索引（sender/receiver 应有索引，需确认 [message.entity.ts](file:///d:/project/nestjs-api/src/modules/websocket/entities/message.entity.ts) 是否有索引定义，没有则后续加 `CREATE INDEX idx_sender_receiver_time ON chat_messages_N(sender, receiver, create_time)`）。短期可接受，长期可加 `chat_conversations` 聚合表。
- **UserService.findAll 的 OR/AND**：已确认 [user.service.ts:127-144](file:///d:/project/nestjs-api/src/modules/user/user.service.ts#L127) 是 AND。本次方案新增 `keyword` 参数走 OR，**不动**原有 userCode/name/mobile 三个字段的 AND 行为，对 admin 后台零影响。
- **TabController length 变更**：现有 `home_controller.dart` 中 `tabController = TabController(length: 3, ...)` 改为 4，注意 `getMessage()` 里的 `tabs.value` 也要同步改 4 项，否则 tab 角标会错位。
- **Flutter 国际化**：若项目用 `'.tr`，需补 `contacts` 键；若没有则直接用中文字符串 `'通讯录'`。
  