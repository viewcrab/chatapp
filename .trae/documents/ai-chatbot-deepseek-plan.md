# AI 聊天机器人方案（Vercel AI SDK + langchain.js + DeepSeek）

## Context

在 PC 端（vite-react-admin）聊天窗口中集成 AI 助手对话能力。用户希望像微信一样，在聊天框右侧点击图标即可与 AI 对话。前端用 Vercel AI SDK（`useChat`）实现流式对话交互，后端用 langchain.js 接入 DeepSeek 在线模型，流式返回 token。

需求确认（已与用户确认）：
- **入口形式**：右侧聊天区 header 加 AI 助手图标，点击从聊天区右端滑出 AI 对话面板（复用 UserInfoPanel 的 absolute + translateX 模式）
- **历史持久化**：仅当前会话内存，关闭聊天窗口/刷新即清空，不建表

## 技术要点

### 1. Vercel AI SDK Data Stream Protocol
`useChat`（`@ai-sdk/react`）默认 POST 到 `api` 端点，body 为 `{ messages: [{role, content}] }`，期望响应为 **Data Stream Protocol**：每个 part 一行，text-delta 格式为 `0:"token"\n`。后端需手动把 langchain 的 token stream 转成此格式写入响应。

### 2. 绕过全局响应包装拦截器
[main.ts:43](file:///d:/project/nestjs-api/src/main.ts#L43) 注册了全局 `WrapResponseInterceptor`，会把返回值包成 `{data, code, message}`，破坏流式响应。沿用 [file.controller.ts](file:///d:/project/nestjs-api/src/modules/file/file.controller.ts#L132-L151) 的 `tempStream` 模式：用 `@Res() res: Response` 直接写响应，响应已通过 res 发出，拦截器的 map 不影响实际输出。

### 3. 流式响应不能用 axios
[http.ts](file:///d:/project/vite-react-admin/src/utils/http.ts) 的 axios 不支持流式读取。`useChat` 内部用浏览器原生 fetch（支持流式），通过 `headers` 选项注入 `x-access-token`。

## 后端实现（nestjs-api）

### 新增依赖
```
@langchain/openai  @langchain/core
```
（`@langchain/openai` 的 `ChatOpenAI` 可配置 `baseURL` 指向 DeepSeek，DeepSeek API 是 OpenAI 兼容的）

### 配置（.env）
```
DEEPSEEK_API_KEY=sk-c13532c6c28a43dda63a27302f749
DEEPSEEK_BASE_URL=https://api.deepseek.com/v1
DEEPSEEK_MODEL=deepseek-chat
```

### 新增 `src/modules/ai/` 模块
- **ai.module.ts**：标准 `@Module`，注册 controller + service
- **ai.service.ts**：
  - `@Injectable()`，构造时读 `ConfigService` 拿 key/baseURL/model
  - 懒加载 `ChatOpenAI` 实例（`streaming: true`，`configuration: { baseURL }`）
  - `streamChat(messages, onToken)`：把 `{role, content}` 转成 langchain 的消息数组（SystemMessage/HumanMessage/AIMessage），调 `model.stream()`，逐 chunk 回调 token
- **ai.controller.ts**：
  - `@Controller('/api/ai')` + `@UseGuards(AuthGuard('jwt'))`
  - `@Post('/chat')`：`@Body() body: { messages }` + `@Res() res: Response`
  - 设置 `Content-Type: text/plain; charset=utf-8`、`x-vercel-ai-data-stream: 1`、`Cache-Control: no-cache`
  - 调 service 流式：每个 token 写 `res.write('0:' + JSON.stringify(token) + '\n')`
  - 结束写 finish part `res.write('d:{"finishReason":"stop","usage":{"promptTokens":0,"completionTokens":0}}\n')` 后 `res.end()`
  - 异常时写 error part `e:${JSON.stringify(error.message)}\n` 并 `res.end()`
- **ai.dto.ts**：`ChatDto { messages: { role: 'system'|'user'|'assistant'; content: string }[] }`

### 注册模块
[app.module.ts](file:///d:/project/nestjs-api/src/app.module.ts#L23) 的 imports 数组加 `AiModule`

### 鉴权说明
流式接口仍用 `@UseGuards(AuthGuard('jwt'))`。前端 `useChat` 的 `headers` 注入 `x-access-token`，Passport 从 header 解析 JWT。

## 前端实现（vite-react-admin）

### 新增依赖
```
ai  @ai-sdk/react
```

### 新增 `src/components/chat/AIChatPanel.tsx`
复用 [UserInfoPanel.tsx](file:///d:/project/vite-react-admin/src/components/chat/UserInfoPanel.tsx#L60-L77) 的 absolute + translateX 滑出模式，但**占满整个右侧聊天区**（`width: 100%`），为 AI 对话提供充足空间：

- 容器：`position: absolute; inset: 0; transform: translateX(100%→0); transition: transform 220ms; zIndex: 20`（盖在 UserInfoPanel 之上）
- 头部（50px）：标题"AI 助手" + 关闭按钮 + 清空对话按钮
- 消息区（flex:1，可滚动）：
  - 用户消息靠右（蓝色气泡），AI 消息靠左（灰色气泡）
  - AI 消息支持基础 markdown（先用 `whitespace-pre-wrap`，后续可接 bytemd Viewer，项目已装 `@bytemd/react`）
  - 流式输出时实时显示 AI 正在生成的文本
  - 加载态显示"AI 正在思考..."打字指示
- 输入区：textarea + 发送按钮；流式生成中显示"停止"按钮（调 `stop()`）

### useChat 配置
```ts
import { useChat } from '@ai-sdk/react';

const token = localStorage.getItem(import.meta.env.VITE_API_TOKEN_NAME || 'x-access-token');
const { messages, input, handleInputChange, handleSubmit, isLoading, stop, error, setMessages } = useChat({
  api: `${import.meta.env.VITE_API_BASE_URL || 'http://localhost:3000'}/api/ai/chat`,
  headers: { [import.meta.env.VITE_API_TOKEN_NAME || 'x-access-token']: token! },
  initialMessages: [{ role: 'assistant', content: '你好，我是 AI 助手，有什么可以帮你？' }],
});
```
- `handleSubmit` 触发 POST，自动解析 data stream
- `messages` 响应式更新（流式 token 实时追加到末尾 assistant message）
- `stop()` 中断生成

### ChatWindow.tsx 改动
[ChatWindow.tsx](file:///d:/project/vite-react-admin/src/components/chat/ChatWindow.tsx):
1. import `RobotOutlined` 图标 + `AIChatPanel`
2. 新增 `const [aiChatOpen, setAiChatOpen] = useState(false)`
3. header 右侧的"聊天信息"图标旁，加"AI 助手"图标按钮（`RobotOutlined`，同样的 hover 高亮样式）
4. 右侧聊天区内，UserInfoPanel 之后挂载：
   ```tsx
   <AIChatPanel open={aiChatOpen} onClose={() => setAiChatOpen(false)} />
   ```
5. AI 面板打开时 zIndex 20 盖在 UserInfoPanel(zIndex 10) 之上，两者独立切换

## 验证

### 后端
1. `cd d:\project\nestjs-api && npm install @langchain/openai @langchain/core`
2. `npx tsc --noEmit` 确认 0 错误
3. `npm run start:dev` 启动
4. 用 curl 测试流式接口（带 token）：
   ```
   curl -N -X POST http://localhost:3000/api/ai/chat -H "x-access-token: <token>" -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"你好\"}]}"
   ```
   应看到 `0:"你"\n0:"好"\n...d:{...}\n` 逐块输出

### 前端
1. `cd d:\project\vite-react-admin && npm install ai @ai-sdk/react`
2. `npx tsc --noEmit` 确认 0 错误（忽略 3d.earth.tsx 预存错误）
3. `npm run dev` 启动
4. 打开聊天窗口 → 点 header 右侧 AI 助手图标 → 面板从右滑出
5. 输入消息发送 → AI 流式逐字回复 → 可中断
6. 点关闭 → 面板滑出隐藏，回到正常聊天

## 注意事项
- DeepSeek key 用户提供的为 `sk-c13532c6c28a43dda63a27302f749`（按原样写入 .env，若实际调用 401 需用户提供完整 key）
- AI 对话历史仅内存，关闭聊天窗口（ChatWindow visible=false）或刷新页面清空；面板内提供"清空对话"按钮重置 `setMessages([])`
- CORS 已在 [main.ts](file:///d:/project/nestjs-api/src/main.ts#L18-L40) 全局放行，流式 fetch 无跨域问题
- AIChatPanel 的 zIndex(20) 高于 UserInfoPanel(10)，两者同时打开时 AI 面板在上
