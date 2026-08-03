# 聊天音视频通话（WebRTC）实施计划

## Context
在 flutter-app / vite-react-admin / nestjs-api 三端已有聊天基础上，加入微信风格的视频/语音通话：聊天框右侧加+号按钮，点击选择视频/语音通话，发起 WebRTC 1对1 通话。

调研发现三端基础已部分就绪：
- **NestJS**：`websocket.gateway.ts` 已有完整 WebRTC 信令转发（`webrtc` / `webrtc:connect` / `webrtc:response` 三个事件），用户身份用 `userInfo.id`，`userClients` Map 按 id 索引 — **信令服务器已可用**
- **PC 端**：`src/utils/websocket.ts` 已有完整信令客户端接口；`src/components/webrtc/WebRTCClient.tsx` 已实现完整 RTCPeerConnection 流程（getUserMedia → offer/answer → ICE）— **但是独立页面，未集成到聊天+号，且只有视频模式**
- **Flutter**：`lib/service/web_socket_service.dart` 已预留 `sendWebRTCConnectRequest` / `sendWebRTCSignal` / `onWebRTCMessage` 等接口；`pubspec.yaml` **未引入 flutter_webrtc**；`AndroidManifest.xml` **缺 RECORD_AUDIO 权限**

## 现状与差距
| 端 | 信令 | WebRTC 客户端 | 通话 UI | +号集成 |
|----|------|--------------|---------|--------|
| NestJS | ✅ 完整 | — | — | — |
| PC | ✅ 完整 | ✅ WebRTCClient.tsx | ⚠️ 独立页面 | ❌ |
| Flutter | ✅ 预留接口 | ❌ 无 flutter_webrtc | ❌ | ❌ |

## 总体方案
- **NestJS**：信令小增强（加 `callType`/`reason`/`webrtc:end` 事件）
- **PC**：把 WebRTCClient 逻辑抽成 `useWebRTC` hook + `CallModal`，集成到 `MessageInput` 的+号
- **Flutter**：引入 `flutter_webrtc`，新建 `WebRTCService` + `CallController` + `CallPage`，集成到 chat 输入栏+号
- 通话结束后在聊天里插入一条 `messageType: 'call'` 系统消息（微信风格"通话时长 02:35"）

---

## 1. NestJS（小调整）

**文件**：`src/modules/websocket/websocket.gateway.ts`

改动：
- `handleWebRTCConnect`：转发 `webrtc:connect` 时携带 `callType: 'video' | 'audio'`，让接收端 UI 区分视频/语音
- `handleWebRTCResponse`：加 `reason` 字段（拒绝原因，可选）
- 新增 `@SubscribeMessage('webrtc:end')`：挂断方通知对方清理资源（转发给对方 `webrtc:end` 事件，含 `from`/`to`/`duration`）
- 复用现有 `message.entity.ts` 的 `messageType` 字段加 `'call'` 类型，通话结束时由发起方通过现有 `CHAT_MESSAGE` 通道发送通话记录消息（内容含时长），无需新表

**不改**：信令核心转发逻辑、用户身份机制、room 机制。

---

## 2. PC 端 vite-react-admin（集成 + 重构）

### 新增
- **`src/components/webrtc/useWebRTC.ts`**：从 `WebRTCClient.tsx` 抽离 RTCPeerConnection 逻辑为 React Hook
  - 参数：`callType: 'video' | 'audio'`、`remoteUser: string`
  - 暴露：`localStream`/`remoteStream`/`isConnected`/`initiateCall`/`acceptCall`/`endCall`/`toggleMute`/`toggleSpeaker`
  - `getLocalStream` 按 callType 决定 `video: true/false`、`audio: true`
  - 复用 `websocketService` 的 `sendWebRTCConnectRequest`/`sendWebRTCSignal`/`onWebRTCMessage`/`onWebRTCConnectRequest`/`onWebRTCConnectResponse`
- **`src/components/webrtc/CallModal.tsx`**：微信风格通话 Modal
  - 视频模式：全屏远程视频 + 右下角本地小窗 PiP + 底部控制栏（静音/扬声器/切换摄像头/挂断）
  - 语音模式：大头像 + 通话时长 + 控制栏（静音/扬声器/挂断）
  - 状态：outgoing（呼叫中）/ incoming（来电，显示接听/拒绝）/ connected（通话中）

### 改造
- **`src/components/chat/MessageInput.tsx`**：右侧加+号 `PlusOutlined` 按钮，点击 `Dropdown` 菜单「视频通话 / 语音通话」，选择后 `onStartCall(callType)` 回调
- **`src/components/chat/ChatWindow.tsx`**：接收 `onStartCall`，打开 `CallModal`，传入当前会话的 `receiverId` + `receiverName`（从 chat store / useChatSession 取）
- **全局来电监听**：在 `ChatWindow`（或 App 根）注册 `onWebRTCConnectRequest`，收到请求时打开 `CallModal`（incoming 状态），传入 `from` + `callType`

### 废弃/保留
- `WebRTCClient.tsx` 可保留作独立调试页（`/admin/webrtc`），生产入口改为聊天+号

---

## 3. Flutter 端（新建 + 集成）

### 依赖与权限
- `pubspec.yaml` 加 `flutter_webrtc: ^0.12.0`（最新稳定版）
- `android/app/src/main/AndroidManifest.xml` 加：
  ```xml
  <uses-permission android:name="android.permission.RECORD_AUDIO" />
  <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
  ```
  （CAMERA 已有）
- `ios/Runner/Info.plist` 加：
  - `NSCameraUsageDescription`：用于视频通话
  - `NSMicrophoneUsageDescription`：用于语音/视频通话

### 新增文件
- **`lib/service/webrtc_service.dart`**：封装 `flutter_webrtc` 的 `RTCPeerConnection`
  - 方法：`createPeerConnection(config, iceServers)` / `getLocalStream(bool video)` / `createOffer` / `createAnswer` / `setLocalDescription` / `setRemoteDescription` / `addIceCandidate` / `toggleMute` / `switchCamera` / `close`
  - 信令通过 `WebSocketService` 转发（调用 `sendWebRTCConnectRequest` / `sendWebRTCSignal` / `sendWebRTCConnectResponse`）
  - ICE servers 配置：默认 `stun:stun.l.google.com:19302`，从 `CONFIG` 读 `iceServers`（留 TURN 配置项）
- **`lib/pages/call/call_controller.dart`**：GetX controller
  - 状态：`callState: idle/outgoing/incoming/connected/ended`、`callType: video/audio`、`direction: outgoing/incoming`
  - 响应式：`localStream`/`remoteStream`/`isMuted`/`isSpeakerOn`/`duration`
  - 方法：`startCall(receiverId, callType)` / `acceptCall()` / `rejectCall()` / `endCall()` / `toggleMute()` / `switchCamera()`
  - 监听 `WebSocketService.onWebRTCMessage` 处理 offer/answer/ice-candidate
  - 通话结束：发 `webrtc:end` + 发通话记录消息（`messageType: 'call'`）+ 关闭 PC + 停流 + `Get.back()`
- **`lib/pages/call/call_page.dart`**：全屏通话 UI
  - 视频：`RTCView` 远程全屏 + 本地小窗 PiP + 底部控制栏（静音/扬声器/切换摄像头/挂断）
  - 语音：大头像 + 通话时长 + 状态文字（呼叫中/来电/通话中）+ 控制栏
  - incoming 状态：显示接听/拒绝按钮（绿色/红色）
- **`lib/routes/routes.dart`**：加 `/call` 路由 + `BindingsBuilder` 注入 `CallController`

### 集成聊天+号
- **`lib/pages/chat/chat_page.dart`** 的 `_buildInputBar`（268-360 行）：在录音按钮左侧加+号 `IconButton`（`Icons.add_circle`），点击 `showModalBottomSheet` 选择「视频通话 / 语音通话」
- 选择后 `Get.toNamed('/call', arguments: {receiverId, receiverName, callType, direction: 'outgoing'})`
- **全局来电监听**：在 `WebSocketService` 连接成功后注册 `onWebRTCConnectRequest`，收到请求时 `Get.toNamed('/call', arguments: {from, callType, direction: 'incoming'})`

### 复用
- `lib/service/web_socket_service.dart` 已有的 WebRTC 信令接口（408-483 行）
- `lib/models/user_model.dart` 的用户信息

---

## 4. 通话流程（三端对称）

**发起方**：
1. 点+号 → 选视频/语音 → 打开通话页（outgoing）
2. `createPeerConnection` → `getLocalStream(video?)` → `sendWebRTCConnectRequest(to)`
3. 收到 `webrtc:response(accepted=true)` → `createOffer` → `sendWebRTCSignal(offer)`
4. 收到 answer → `setRemoteDescription` → ICE 交换 → connected
5. 对方拒绝/超时 → 提示 + 关闭 + 返回

**接收方**：
1. 收到 `webrtc:connect(REQUEST)` → 打开通话页（incoming，显示接听/拒绝）
2. 接听 → `sendWebRTCConnectResponse(true)` → `createPeerConnection` → `getLocalStream` → 等 offer
3. 收到 offer → `setRemoteDescription` → `createAnswer` → `sendWebRTCSignal(answer)` → ICE 交换 → connected
4. 拒绝 → `sendWebRTCConnectResponse(false)` → 关闭

**挂断**：任意方挂断 → 发 `webrtc:end` → 对方收到关闭 → 双方 close PC + stop stream + 发通话记录消息

---

## 实施步骤
1. **NestJS**：改 `websocket.gateway.ts`（加 callType/reason/webrtc:end）— 0.5h
2. **PC**：抽 `useWebRTC` hook + `CallModal` + `MessageInput` 加+号 + 全局来电监听 — 1天
3. **Flutter**：依赖+权限配置 → `webrtc_service` → `call_controller` → `call_page` → 路由 → chat 集成 — 1.5天
4. **联调**：内网 PC↔Flutter 视频通话/语音通话/来电/挂断 — 0.5天

---

## 验证（端到端）
1. 内网 PC ↔ Flutter 视频通话：双方音视频正常，可静音/切换摄像头
2. 内网 PC ↔ Flutter 语音通话：音频正常，无视频
3. 来电流程：PC 发起 → Flutter 弹来电页 → 接听/拒绝
4. 挂断：任一方挂断，对方通话页关闭，聊天列表出现"通话时长 xx:xx"消息
5. Android 首次通话弹相机/麦克风授权
6. 弱网/跨网：STUN 不通时 TURN（后续配置 coturn）

## 关键文件清单
**NestJS**：`src/modules/websocket/websocket.gateway.ts`

**PC**：`src/components/chat/MessageInput.tsx`(改) + `src/components/chat/ChatWindow.tsx`(改) + `src/components/webrtc/useWebRTC.ts`(新) + `src/components/webrtc/CallModal.tsx`(新)

**Flutter**：`pubspec.yaml` + `android/app/src/main/AndroidManifest.xml` + `ios/Runner/Info.plist` + `lib/service/webrtc_service.dart`(新) + `lib/pages/call/call_controller.dart`(新) + `lib/pages/call/call_page.dart`(新) + `lib/routes/routes.dart`(改) + `lib/pages/chat/chat_page.dart`(改)

## 风险与注意
- **flutter_webrtc 版本兼容**：需与 Flutter 3.35.2 / Dart 3.9 兼容，首次 `flutter pub get` 验证
- **Web 平台**：flutter_webrtc 在 Web 上需额外配置（HTML audio/video element），如 Flutter Web 需通话，需额外适配。当前优先 Android，Web 后续
- **TURN 部署**：内网 STUN 够用；跨网/对称 NAT 需 coturn TURN 服务器（后续部署）
- **iOS 真机**：WKWebView 之外的 RTCView 需真机测试，模拟器摄像头不可用
