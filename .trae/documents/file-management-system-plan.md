# 文件管理系统实现计划

## Context（背景与目的）

需要一个完整的文件管理系统：上传时返回临时地址（2 小时有效）+ 临时数据库 id，业务确认后才正式入库转永久存储；文件入库后访问次数+1、更新时间刷新（秒级时间戳）。目的：避免上传后不用的文件堆积——先入临时区，确认后再转永久存储，未确认的 2 小时后自动清理。

前端在 vite-react-admin 做一个文件管理列表页，支持上传、查看访问次数、删除。

## 已确认的关键决策

1. **存储方式**：本地磁盘（`uploads/temp/` + `uploads/permanent/` 两个目录）
2. **2 小时起算**：从上传完成那一刻开始
3. **permanent 参数含义**：意图标识。所有上传都先入临时库（返回临时 id + 临时 URL）。**临时文件可在页面手动管理**：手动转永久（无论原意图是 Y/N 都允许）、手动删除。调用「完成/转永久」接口时把文件从临时区移到永久区 + 正式入库
4. **访问计数**：每次调用「生成访问地址」接口时 +1
5. **临时文件也要能管理**：列表页可切换「永久/临时」两个 tab，临时 tab 能看到所有未过期的临时文件，

## 后端实现（NestJS）

### 1. 数据库表设计（2 张表）

**file_temp**（临时文件表）—— 上传后未确认的记录
| 字段 | 类型 | 说明 |
|---|---|---|
| id | varchar(16) PK | nanoid（即"临时数据库 id"） |
| original_name | varchar(255) | 原文件名 |
| storage_name | varchar(255) | 存储文件名（nanoid.ext） |
| storage_path | varchar(500) | 临时区相对路径 |
| mime_type | varchar(100) | MIME 类型 |
| size | int unsigned | 文件大小（字节） |
| permanent_intent | char(1) | 意图标识 'Y'/'N' |
| expire_at | int unsigned | 过期时间戳（上传时间 + 7200 秒） |
| create_time | int unsigned | 上传时间 |
| update_time | int unsigned | 更新时间 |

**file_record**（永久文件表）—— 确认入库后的记录
| 字段 | 类型 | 说明 |
|---|---|---|
| id | varchar(16) PK | nanoid（即"文件 id"） |
| original_name | varchar(255) | 原文件名 |
| storage_name | varchar(255) | 存储文件名 |
| storage_path | varchar(500) | 永久区相对路径 |
| mime_type | varchar(100) | MIME 类型 |
| size | int unsigned | 文件大小 |
| access_count | int unsigned | 访问次数（默认 0） |
| create_time | int unsigned | 入库时间 |
| update_time | int unsigned | 最后访问时间（每次生成 URL +1 秒） |

实体文件遵循 [user.entity.ts](file:///g:/project/nestjs-api/src/entities/user.entity.ts) 的约定：`@PrimaryColumn` + `nanoid(16)`、`createTime/updateTime` 用 `int unsigned` + `getTimeInt()`。

### 2. API 设计

所有接口加 `@UseGuards(AuthGuard('jwt'))`，路径前缀 `/api/file`。返回格式由 [wrapResponseInterceptor.ts](file:///g:/project/nestjs-api/src/filter/wrapResponseInterceptor.ts) 全局包装为 `{code, data, msg}`。

| 接口 | 方法 | 路径 | 说明 |
|---|---|---|---|
| 上传 | POST | `/api/file/upload` | multipart/form-data，参数 `file` + `permanentIntent`(Y/N)。保存到 `uploads/temp/{date}/{nanoid}.ext`，创建 file_temp 记录。返回 `{ tempId, tempUrl, expireAt, permanentIntent }` |
| 转永久（确认入库） | POST | `/api/file/confirm` | 参数 `tempId`。**无论 permanentIntent 是 Y 还是 N 都允许调用**：移动文件到 permanent 区 + 创建 file_record + 删 file_temp，返回 `{ fileId, permanentUrl }`。这是「手动变永久」的能力 |
| 生成访问地址 | GET | `/api/file/access/:id` | 查 file_record，`accessCount+1`、`updateTime=getTimeInt()`。返回 `{ url, accessCount }` |
| 永久文件列表 | GET | `/api/file/list` | 分页查询 file_record，参数 `page/pageSize/originalName?/mimeType?` |
| 临时文件列表 | GET | `/api/file/temp-list` | 分页查询 file_temp（**只返回未过期的**），参数 `page/pageSize/originalName?/mimeType?/includeExpired?`（includeExpired=true 时也返回已过期但未清理的） |
| 文件详情 | GET | `/api/file/detail/:id` | 单条永久文件记录 |
| 临时文件详情 | GET | `/api/file/temp-detail/:tempId` | 单条临时文件记录 |
| 删除永久文件 | DELETE | `/api/file/:id` | 删 file_record + 物理文件 |
| 删除临时文件 | DELETE | `/api/file/temp/:tempId` | 删 file_temp + 物理文件（**手动删除临时文件**） |
| 清理过期 | POST | `/api/file/cleanup` | 手动触发清理过期临时文件（也用于定时任务） |

### 3. 静态文件服务

修改 [main.ts](file:///g:/project/nestjs-api/src/main.ts)，在 `NestFactory.create` 后加：

```ts
import { NestExpressApplication } from '@nestjs/platform-express';
import { join } from 'path';

const app = await NestFactory.create<NestExpressApplication>(AppModule);
app.useStaticAssets(join(__dirname, '..', 'uploads'), {
  prefix: '/static/',  // 访问前缀
});
```

- 临时文件访问：`http://host/static/temp/{date}/{nanoid}.ext` —— 但要检查 `file_temp.expire_at`，过期的返回 410 Gone
- 永久文件访问：`http://host/static/permanent/{date}/{nanoid}.ext`

**临时 URL 鉴权方案**：临时 URL 不直接暴露静态路径，而是 `/api/file/temp-access/:tempId`，接口检查 `expire_at > now` 后返回文件流。这样 2 小时过期逻辑由后端严格保证。

### 4. 定时清理任务

用 `@nestjs/schedule`（需安装）+ `@Cron('0 * * * *')` 每小时扫描 `file_temp` 表，删除 `expire_at < now` 的记录和对应物理文件。

### 5. 模块结构（参考 [category 模块](file:///g:/project/nestjs-api/src/modules/category/category.module.ts)）

```
src/modules/file/
├── file.module.ts        // 模块定义，导入 TypeOrmModule.forFeature([FileTemp, FileRecord])
├── file.controller.ts    // 接口路由
├── file.service.ts      // 业务逻辑
├── file.dto.ts           // DTO（ConfirmDto、QueryFileDto）
└── entities/
    ├── file-temp.entity.ts   // file_temp 实体
    └── file-record.entity.ts // file_record 实体
```

实体放在 `src/entities/`（与现有约定一致），或 `src/modules/file/entities/`（也支持，TypeORM 会扫描）。**采用 `src/entities/`** 保持一致。

### 6. 新增依赖

```bash
cd g:\project\nestjs-api
pnpm add multer @nestjs/platform-express @nestjs/schedule
pnpm add -D @types/multer
```

`@nestjs/platform-express` 已存在；multer 和 @nestjs/schedule 需要新装。

## 前端实现（vite-react-admin）

### 1. 新增文件

```
src/api/file.api.ts                          // API 封装
src/pages/admin/file/file.subpage.tsx        // 列表页面
src/pages/admin/file/file.config.tsx        // 表格列/搜索/表单配置
```

### 2. API 封装（src/api/file.api.ts）

参考 [user.api.ts](file:///g:/project/vite-react-admin/src/api/user.api.ts) 风格，调用 [http.ts](file:///g:/project/vite-react-admin/src/utils/http.ts) 的 axios 实例。包含：
- `uploadFile(file, permanentIntent)` —— 用 FormData + `Content-Type: multipart/form-data`，调 `/api/file/upload`
- `confirmFile(tempId)` —— 调 `/api/file/confirm`（手动转永久）
- `getAccessUrl(id)` —— 调 `/api/file/access/:id`（永久文件生成访问 URL）
- `getFileList(params)` —— 调 `/api/file/list`（永久文件列表）
- `getTempFileList(params)` —— 调 `/api/file/temp-list`（临时文件列表）
- `deleteFile(id)` —— 调 `/api/file/:id`（删永久文件）
- `deleteTempFile(tempId)` —— 调 `/api/file/temp/:tempId`（删临时文件）
- `cleanupExpired()` —— 调 `/api/file/cleanup`（手动清理过期）

### 3. 文件管理页面

参考 [auth.user.subpage.tsx](file:///g:/project/vite-react-admin/src/pages/admin/auth/user/auth.user.subpage.tsx) + [auth.user.config.tsx](file:///g:/project/vite-react-admin/src/pages/admin/auth/user/auth.user.config.tsx) 模式，用 `LayoutPage + ListTable + SearchHeader` 三件套。

**顶部用 antd `Tabs` 切换两个 tab**：
- **「永久文件」tab**：调 `/api/file/list`，展示 file_record 数据
- **「临时文件」tab**：调 `/api/file/temp-list`，展示 file_temp 数据（含过期倒计时）

**永久文件表格列**：
| 列 | 说明 |
|---|---|
| 原文件名 | originalName |
| 类型 | mimeType（图标+文字） |
| 大小 | size（格式化为 KB/MB） |
| 访问次数 | accessCount |
| 创建时间 | createTime（秒→格式化） |
| 最后访问 | updateTime（秒→格式化） |
| 操作 | 复制访问地址 / 下载 / 删除 |

**临时文件表格列**：
| 列 | 说明 |
|---|---|
| 原文件名 | originalName |
| 类型 | mimeType |
| 大小 | size |
| 上传意图 | permanentIntent（Y/N 标签） |
| 过期时间 | expireAt（秒→格式化 + 倒计时显示，已过期标红） |
| 上传时间 | createTime |
| 临时地址 | tempUrl（可复制） |
| 操作 | **转永久** / **删除** |

**功能**：
- 工具栏「上传文件」按钮（两个 tab 都有，都进入临时区） → 弹出 antd `Modal` + `Upload` 组件
- 上传时可选「上传意图」单选：永久（permanentIntent=Y）/ 临时（permanentIntent=N），都先进临时区
- 上传成功显示临时 URL（可复制）
- **临时文件 tab 的「转永久」按钮** → 调 `confirm(tempId)` → 成功后从临时 tab 消失，切到永久 tab 能看到
- **临时文件 tab 的「删除」按钮** → 二次确认后调 `DELETE /api/file/temp/:tempId` 删记录+物理文件
- 永久文件 tab 的「复制访问地址」调 `getAccessUrl` 后将 URL 写入剪贴板
- 永久文件 tab 的「删除」二次确认
- 两个 tab 都支持按文件名、类型搜索

### 4. 路由和菜单

参考 [menu-layout.tsx](file:///g:/project/vite-react-admin/src/components/layout/menu-layout.tsx) 现有结构，新增菜单项「文件管理」，路径 `/admin/file`。由于菜单是后端 `getUserMenuTree` 返回的，**需要后端在菜单表里新增一条记录**（路径 `/admin/file`、组件路径 `admin/file/file.subpage`）。前端的路由注册要看 [permission-guard.tsx](file:///g:/project/vite-react-admin/src/components/permission-guard.tsx) 是否动态从菜单生成——如果是，加菜单表记录即可；如果不是，需要在 router 配置里手动加。

## 实现步骤（按顺序执行）

### 阶段 1：后端基础
1. **修复 app.module.ts**：`git checkout HEAD -- src/app.module.ts`
2. **安装依赖**：`pnpm add multer @nestjs/schedule && pnpm add -D @types/multer`
3. **修改 main.ts**：加 `useStaticAssets` 配置（用 `NestExpressApplication` 类型）
4. **创建实体**：`file-temp.entity.ts`、`file-record.entity.ts`（放在 `src/entities/`）
5. **创建模块**：`src/modules/file/` 下 4 个文件
6. **注册模块**：在 app.module.ts 的 imports 数组加 `FileModule`
7. **创建上传目录**：`uploads/temp/`、`uploads/permanent/`（加 .gitkeep）

### 阶段 2：后端接口
8. **实现 upload 接口**：用 `@UseInterceptors(FileInterceptor('file'))` + `multer.diskStorage`
9. **实现 confirm 接口**：手动转永久——移动文件到 permanent 区 + 创建 file_record + 删 file_temp（无视 permanentIntent）
10. **实现 access 接口**：永久文件计数 +1
11. **实现 list/temp-list/detail/temp-detail 接口**
12. **实现 delete 接口**：删永久文件；实现 delete temp 接口：删临时文件
13. **实现 temp-access 接口**：检查过期后返回文件流
14. **实现定时清理任务**：`@Cron('0 * * * *')`

### 阶段 3：前端
15. **API 封装**：`src/api/file.api.ts`（含永久/临时两套列表+删除）
16. **页面配置**：`file.config.tsx`（永久表格列 + 临时表格列 + 上传 Modal）
17. **页面组件**：`file.subpage.tsx`（Tabs 切换永久/临时 + ListTable + Upload）
18. **路由/菜单**：后端加菜单记录，前端按需注册路由

### 阶段 4：验证
19. 启动后端，用 Swagger（http://localhost:3000/api-docs）测：
    - upload → 临时 tab 看到记录
    - temp-list → 临时列表
    - confirm → 转永久成功
    - temp-list → 临时 tab 记录消失
    - list → 永久 tab 看到记录
    - access → accessCount+1
    - delete temp → 删临时文件
    - delete → 删永久文件
20. 启动前端，上传图片 → 切到临时 tab 查看 → 「转永久」 → 切到永久 tab 查看 → 复制地址 → 删除
21. 验证 2 小时过期：手动把 file_temp.expire_at 改成过去时间，调 cleanup 接口验证清理

## 复用的现有工具/约定

| 用途 | 文件 |
|---|---|
| 秒级时间戳 | [src/utils/index.ts](file:///g:/project/nestjs-api/src/utils/index.ts) 的 `getTimeInt()` |
| nanoid 主键 | [user.entity.ts](file:///g:/project/nestjs-api/src/entities/user.entity.ts) 的 `nanoid(16)` |
| 响应包装 | [wrapResponseInterceptor.ts](file:///g:/project/nestjs-api/src/filter/wrapResponseInterceptor.ts) 全局拦截器 |
| JWT 鉴权 | `@UseGuards(AuthGuard('jwt'))` |
| 模块结构 | [category 模块](file:///g:/project/nestjs-api/src/modules/category/category.module.ts) |
| 前端 API 风格 | [user.api.ts](file:///g:/project/vite-react-admin/src/api/user.api.ts) |
| 前端列表页 | [auth.user.subpage.tsx](file:///g:/project/vite-react-admin/src/pages/admin/auth/user/auth.user.subpage.tsx) |

## 验证方法（端到端）

1. **上传**：`POST /api/file/upload`（form-data，permanentIntent=N）→ 返回 tempId + tempUrl
2. **临时列表**：`GET /api/file/temp-list` → 看到刚上传的临时文件，含过期时间
3. **访问临时 URL**：GET tempUrl → 200 OK；改 expire_at 到过去 → 410 Gone
4. **手动转永久**：`POST /api/file/confirm` { tempId } → 返回 fileId + permanentUrl（无论 permanentIntent 是 Y/N）
5. **临时列表再查**：tempId 消失
6. **永久列表**：`GET /api/file/list` → 看到转永久后的文件
7. **生成访问地址**：`GET /api/file/access/{fileId}` → 返回 url，accessCount=1；再调一次 accessCount=2
8. **删除永久文件**：`DELETE /api/file/{id}` → 记录和物理文件都没了
9. **删除临时文件**：上传一个新文件不转永久，`DELETE /api/file/temp/{tempId}` → 临时记录和物理文件都没了
10. **定时清理**：手动把 file_temp.expire_at 改过去，`POST /api/file/cleanup` → 临时文件被清理
11. **前端页面**：访问 `/admin/file` → 切到临时 tab 上传 → 转永久 → 切到永久 tab 查看 → 复制地址 → 删除

## 注意事项

- **synchronize: true**（开发环境）：实体建表自动完成，无需手动建表 SQL
- **文件移动**：confirm 时用 `fs.rename` 跨目录移动（注意同盘才能 rename，跨盘要用 copy+delete）
- **并发上传**：nanoid 主键 + multer diskStorage 的 filename 用 nanoid，避免冲突
- **大文件**：multer 默认限制 1MB，需要在 FileInterceptor 配置 `limits: { fileSize: 50 * 1024 * 1024 }`（50MB）
- **静态文件路径**：`/static/` 前缀，避免和 `/api/` 冲突
