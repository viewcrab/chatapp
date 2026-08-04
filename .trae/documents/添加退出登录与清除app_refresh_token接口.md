# 添加退出登录（Flutter / PC）+ 后端清除 app_refresh_token 接口

## Context（背景）

当前 Flutter app 与 PC 端都没有"真正"的退出登录：
- **Flutter**：`lib/pages/user/code/user_code.dart` 已有一个"退出登录"按钮（L79-92），但 `UserCodeController.logout()` → `clearSavedAccount()` 只清了部分 SharedPreferences（password/rememberMe/userCode/userName/parkCode/orgId），**没有**：调用后端接口、清除 auth_controller 的 token 与用户模型、断开 websocket。退出后服务端 `app_refresh_token` 仍在，刷新 token 流程仍可换发新 JWT，等于没真正退出。
- **PC**：`src/pages/admin/index.page.tsx` 的 `dropdownItems` 下拉菜单里**没有退出项**；`handleLogout()` 已存在（L40-47）但未被任何 UI 调用，且只清 localStorage + 跳转，**没有断开 websocket**。
- **后端**：`UserController`（`/api/user`）无 logout 端点；`UserService.findUserCode`（Flutter 登录）在 [user.service.ts:255](file:///d:/project/nestjs-api/src/modules/user/user.service.ts#L255) 把 `appRefreshToken` 写入 user 表，但无处清除。`loginPC`（PC 登录）不写 `appRefreshToken`。

目标：Flutter 退出时调用后端清除 `app_refresh_token`，并做完整本地清理；PC 下拉菜单加退出项并断开 websocket；后端新增 logout 接口。

## 后端改动（nestjs-api）

### 1. `src/modules/user/user.service.ts` — 新增清 token 方法

在 `findUserCode` 附近新增：
```ts
async clearAppRefreshToken(userId: string): Promise<void> {
  if (!userId) return;
  await this.userRepository.update(userId, { appRefreshToken: null } as any);
}
```
（User 实体 `appRefreshToken` 列为 varchar(1024) nullable，置 null 即可；`as any` 规避 TS 中 string 类型不可空的检查。）

### 2. `src/modules/user/user.controller.ts` — 新增 logout 端点

仿照其他鉴权端点（`@UseGuards(AuthGuard('jwt'))` + `@Req() req: ReqContext` 取 `req.user.id`）新增：
```ts
@UseGuards(AuthGuard('jwt'))
@Post('/logout')
@ApiOperation({ summary: '退出登录（清除 app_refresh_token）' })
@ApiResponse({ status: 200, description: '退出成功' })
async logout(@Req() req: ReqContext) {
  await this.userService.clearAppRefreshToken(req.user?.id);
  return { message: '退出成功' };
}
```
返回值经全局 `WrapResponseInterceptor` 自动包成 `{data:{message:'退出成功'}, code:200, message:'success'}`，与前端 `res.code===200` 判定一致。JWT 鉴权走 `x-access-token` header（Flutter/PC http 拦截器均自动带）。

## Flutter 改动（flutter-app）

### 1. `lib/api/common.api.dart` — 新增 logout API

仿 `loginUser` 模式：
```dart
static Future<Map<String, dynamic>> logout() async {
  final response = await http.post('/api/user/logout');
  return response.data;
}
```
http 拦截器（[http.dart:78-79](file:///d:/project/flutter-app/lib/http/http.dart#L78-L79)）自动带 `x-access-token`，无需手动传 token。

### 2. `lib/pages/user/code/user_code_controller.dart` — 重写 `logout()`

现状 `logout()` 只调 `clearSavedAccount()`。改为完整退出流程（按钮已在 user_code.dart L79-92，无需新增 UI）：
1. 弹确认框（保留现有 CupertinoAlertDialog）。
2. 确认后 `isLoggingOut.value = true`。
3. **best-effort 调 `CommonApi.logout()`**（try/catch，失败不阻塞——断网时也要能退出）。
4. **断开 websocket** `Get.find<WebSocketService>().disconnect()`（后端 `handleDisconnect` 自动从 onlineUsers 移除，无需发消息）。
5. **清 auth_controller** `Get.find<AuthController>().clearUser()`（清 token + user 模型 + GetStorage `user_data`）。
6. 清 SharedPreferences（复用 `clearSavedAccount` 的清理逻辑，但去掉其 loading/snackbar，避免与 isLoggingOut 冲突——把 SharedPreferences 清理抽成 `_clearLocalPrefs()` 私有方法，`clearSavedAccount` 和 `logout` 共用）。
7. `Get.offAllNamed('/login')`。
8. `finally` 里 `isLoggingOut.value = false`。

`clearSavedAccount()`（切换用户用）改为调用 `_clearLocalPrefs()` + 原有 snackbar，行为不变。

### 3. `lib/pages/user/code/user_code.dart`

无需改 UI（退出登录按钮已存在）。仅依赖 controller 的新逻辑。

## PC 改动（vite-react-admin）

### `src/pages/admin/index.page.tsx`

1. **dropdownItems 加退出项**（L50-75 数组末尾追加）：
```ts
{ type: 'divider' },
{ key: 'logout', label: '退出登录', icon: <LogoutOutlined /> },
```
（`LogoutOutlined` 已在 L13 导入。）

2. **Dropdown 绑定 onClick**（L144）：把 `menu={{ items: dropdownItems }}` 改为 `menu={{ items: dropdownItems, onClick: handleMenuClick }}`，新增：
```ts
const handleMenuClick: MenuProps['onClick'] = ({ key }) => {
  if (key === 'logout') handleLogout();
};
```

3. **handleLogout 增加断开 websocket**（L40-47）：
```ts
const handleLogout = () => {
  websocketService.disconnect(); // 后端 handleDisconnect 自动移除在线状态
  localStorage.removeItem(import.meta.env.VITE_API_TOKEN_NAME || 'x-access-token');
  setUserInfo(null);
  navigate('/login');
};
```
PC 不调用后端 logout 接口（`loginPC` 不写 `app_refresh_token`，无需清除；PC 退出纯客户端即可）。`websocketService` 已在 L21 导入。

## 验证

1. **后端**：`npx tsc --noEmit` 0 错误；启动后端，用带 token 的请求 POST `/api/user/logout`，返回 `{code:200}`，查库确认该用户 `app_refresh_token` 变为 null。
2. **Flutter**：`flutter analyze` 无 error。真机登录后进 帐户页 → 退出登录 → 确认：① 看后端日志 socket disconnect + 用户从 onlineUsers 移除；② 查库 `app_refresh_token` 为 null；③ app 跳到登录页；④ 重新进 app 不再自动登录（token 已清）。断网下退出仍能跳登录页（best-effort）。
3. **PC**：登录后点右上角头像下拉 → 退出登录 → ① 跳到 /login；② websocket 断开、后端 onlineUsers 移除该用户；③ localStorage token 已清，刷新停在登录页。
4. **回归**：Flutter 切换用户（`clearSavedAccount` 路径）仍正常。
