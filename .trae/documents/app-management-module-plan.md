# 应用管理模块 实现方案

## Context（背景与目标）

需要新建一个「应用管理」模块，用于管理各类应用（原生 App / H5 / 小程序）。

核心需求：
1. 应用基础信息：名称、编码、描述、图标、应用类型
2. **多版本历史**：每个应用可发布多个版本，版本含版本号、更新内容
3. **应用类型用现有快码维护**（app / h5 / 小程序），复用 `QuickCodeSelect` 组件
4. **图标与包文件上传复用现有文件管理模块**：应用记录只存 `fileId` 引用，文件模块负责上传/存储/流式访问
5. 版本记录同时支持「包文件」（apk/ipa/wxapkg）和「访问 URL」（h5 等）两个字段

## 数据库表设计

### 表1 `app`（应用基础信息）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | varchar(16) PK | nanoid(16) |
| app_name | varchar(100) | 应用名称 |
| app_code | varchar(100) UNIQUE | 应用编码 |
| description | text NULL | 应用描述 |
| app_type | varchar(50) | 应用类型（快码 value：app/h5/mini_program） |
| icon_file_id | varchar(16) NULL | 图标文件 id（引用 file_record.id） |
| enabled | char(1) default 'Y' | 是否可用（软删除） |
| create_time | int unsigned | 秒级时间戳 |
| update_time | int unsigned | 秒级时间戳 |

### 表2 `app_version`（应用版本记录）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | varchar(16) PK | nanoid(16) |
| app_id | varchar(16) | 引用 app.id（索引） |
| version | varchar(50) | 版本号（如 1.0.0） |
| update_content | text NULL | 更新内容 / changelog |
| package_file_id | varchar(16) NULL | 包文件 id（引用 file_record.id） |
| access_url | varchar(500) NULL | 访问 URL（h5 等无需包文件的场景） |
| enabled | char(1) default 'Y' | 是否可用 |
| create_time | int unsigned | 发布时间 |
| update_time | int unsigned | 更新时间 |

> 两表均通过 TypeORM `synchronize`（开发环境开启）自动建表，无需手写 migration。

## 后端实现（g:\project\nestjs-api\src\modules\app\）

### 文件结构

```
src/modules/app/
├── entities/
│   ├── app.entity.ts          # App 实体
│   └── app-version.entity.ts  # AppVersion 实体
├── app.dto.ts                  # CreateAppDto / UpdateAppDto / QueryAppDto
│                                # CreateAppVersionDto / UpdateAppVersionDto / QueryAppVersionDto
├── app.service.ts              # 业务逻辑（CRUD + 版本管理）
├── app.controller.ts           # REST 控制器
└── app.module.ts               # 模块定义
```

### 实体字段模式（对齐现有 user.entity.ts 风格）

参考 [user.entity.ts](file:///g:/project/nestjs-api/src/entities/user.entity.ts)：
- `@PrimaryColumn() id: string = nanoid(16)`
- 时间戳 `@Column({ name: 'create_time', type: 'int', unsigned: true, default: getTimeInt() })`
- `getTimeInt` 来自 `@app/utils`
- `enabled` 用 `'Y'/'N'`
- `AppVersion` 加 `@Index(['appId'])` 优化按应用查询

### 控制器路由（对齐 user.controller.ts 模式）

参考 [user.controller.ts](file:///g:/project/nestjs-api/src/modules/user/user.controller.ts) 风格：`@Controller('/api/app')` + `@UseGuards(AuthGuard('jwt'))` + `ValidationPipe`。

**应用基础信息：**
| 方法 | 路径 | 说明 |
|------|------|------|
| POST | /api/app/create | 创建应用 |
| POST | /api/app/update | 更新应用 |
| POST | /api/app/delete | 删除应用（软删除 enabled=N，body: id） |
| GET | /api/app/query | 分页查询（支持 appName/appCode/appType 模糊搜索） |
| GET | /api/app/detail/:id | 应用详情（含最新版本 latestVersion） |

**版本记录：**
| 方法 | 路径 | 说明 |
|------|------|------|
| POST | /api/app/version/create | 发布新版本（校验 version 同应用下唯一） |
| POST | /api/app/version/update | 更新版本 |
| POST | /api/app/version/delete | 删除版本 |
| GET | /api/app/version/query | 分页查询某应用版本列表（param: appId） |
| GET | /api/app/version/detail/:id | 版本详情 |

### DTO 设计要点

- `CreateAppDto`：appName、appCode（校验唯一）、appType、description?、iconFileId?
- `CreateAppVersionDto`：appId、version、updateContent?、packageFileId?、accessUrl?
  - 校验：同一 appId 下 version 唯一（service 层查重）
  - 校验：packageFileId 与 accessUrl 至少填一个（service 层校验）

## 文件上传集成（前端驱动，零后端耦合）

**不注入 FileService**，应用模块只存 `fileId` 引用，文件模块负责全部上传/存储/流式访问。

### 上传流程（复用 [file.api.ts](file:///g:/project/vite-react-admin/src/api/file.api.ts)）

参考 [file.service.ts:63-106](file:///g:/project/nestjs-api/src/modules/file/file.service.ts) upload 返回 `{ tempId, tempUrl, expireAt, originalName, size, mimeType }`：

1. **上传**：`uploadFile(file, 'Y')` → 得到 `tempId` + `tempUrl`（用于图标即时预览）
2. **保存时转永久**：`confirmFile(tempId)` → 得到 `fileId`
3. **存引用**：将 `fileId` 存入 `app.iconFileId` 或 `app_version.packageFileId`
4. **展示**：图标 `<img src="/api/file/perm-stream/:fileId">`（公开流，无时限，不暴露 /static/ 真实路径）

> 若用户取消编辑，临时文件 2 小时后由文件模块定时任务自动清理，无需应用模块处理。

## 快码种子数据（APP_TYPE 组）

参考 [quickCode.service.ts:110-115](file:///g:/project/nestjs-api/src/modules/quickCode/quickCode.service.ts) `findByGroupValue` 查询逻辑（`where: { groupCode: groupValue }`）。

新建 `sql/app-type-quickcode.sql`（幂等）：

```sql
-- 快码组（已存在则跳过）
INSERT INTO quick_code_group (group_label, group_value, icon, `desc`, create_time, update_time)
SELECT '应用类型', 'APP_TYPE', NULL, '应用类型：app/h5/小程序', UNIX_TIMESTAMP(), UNIX_TIMESTAMP()
WHERE NOT EXISTS (SELECT 1 FROM quick_code_group WHERE group_value = 'APP_TYPE');

-- 三个根快码（已存在则跳过）
INSERT INTO quick_code (pid, group_code, label, value, path, icon, `desc`, create_time, update_time)
SELECT * FROM (
  SELECT NULL, 'APP_TYPE', 'APP', 'app', '/app', NULL, '原生App', UNIX_TIMESTAMP(), UNIX_TIMESTAMP() UNION ALL
  SELECT NULL, 'APP_TYPE', 'H5', 'h5', '/h5', NULL, 'H5应用', UNIX_TIMESTAMP(), UNIX_TIMESTAMP() UNION ALL
  SELECT NULL, 'APP_TYPE', '小程序', 'mini_program', '/mini_program', NULL, '小程序', UNIX_TIMESTAMP(), UNIX_TIMESTAMP()
) t
WHERE NOT EXISTS (SELECT 1 FROM quick_code WHERE value IN ('app','h5','mini_program'));
```

前端应用类型选择复用 [QuickCodeSelect.tsx](file:///g:/project/vite-react-admin/src/components/quickCodeSelect/QuickCodeSelect.tsx)：`<QuickCodeSelect type="APP_TYPE" ... />`。

## 前端实现（g:\project\vite-react-admin\src\）

### 文件结构

```
src/api/app.api.ts                          # API 封装 + 类型定义
src/pages/admin/app/
├── app.config.tsx                          # 表格列、操作按钮、搜索配置
├── app.subpage.tsx                         # 应用列表主页 + 编辑 Modal + 版本管理 Drawer
└── app-version.config.tsx                  # 版本表格列、操作配置（Drawer 内用）
```

### app.api.ts 类型

```ts
export interface AppVo { id; appName; appCode; description; appType; iconFileId; enabled; createTime; updateTime; latestVersion?; }
export interface AppVersionVo { id; appId; version; updateContent; packageFileId; accessUrl; enabled; createTime; updateTime; }
```

### 页面交互（app.subpage.tsx）

参考 [file.subpage.tsx](file:///g:/project/vite-react-admin/src/pages/admin/file/file.subpage.tsx) 的 LayoutPage + ListTable + Modal 模式：

1. **应用列表**：ListTable 展示应用，列含图标（`<img src=perm-stream/:iconFileId>`）、名称、编码、类型（快码 label）、最新版本、操作
2. **操作按钮**：编辑、版本管理、删除
3. **编辑 Modal**：表单含
   - 应用名称、应用编码、应用描述
   - 应用类型：`<QuickCodeSelect type="APP_TYPE" />`
   - 图标上传：`<Upload>` 调 `uploadFile` → 预览 tempUrl → 保存时 `confirmFile` 得 fileId
4. **版本管理 Drawer**（点「版本管理」打开）：
   - Drawer 内嵌 ListTable 展示该应用版本列表
   - 「发布新版本」按钮 → 版本 Modal（版本号、更新内容、包文件上传、访问 URL）
   - 每行：编辑、删除

### 路由

自动路由：`app.subpage.tsx` → `/app`（[App.tsx](file:///g:/project/vite-react-admin/src/App.tsx) 的 `import.meta.glob` 机制，文件名点号转斜杠）。

## 菜单注册

参考 [file-menu.sql](file:///g:/project/nestjs-api/sql/file-menu.sql) 模式，在 `resource` 表新增「应用管理」菜单：

```sql
INSERT INTO resource (id, pid, resource_name, resource_code, resource_path, type, resource_type, system, icon, extend, create_time, sort, update_time, create_user, update_user, enabled)
SELECT 'appMgmtMenu0801', 'Hm9uvjSnAwsJCp4y', '应用管理', 'app:manage', '/app', 'PAGE', 'PC', 'system', 'icon-app', '{"order":7}', UNIX_TIMESTAMP(), 7, UNIX_TIMESTAMP(), 'admin', 'admin', 'Y'
WHERE NOT EXISTS (SELECT 1 FROM resource WHERE id = 'appMgmtMenu0801');
```

并为管理员角色分配（参考 file-menu.sql 的 role_resource 关联部分）。

## 实施步骤

1. **后端**：创建 `src/modules/app/` 全部文件（2 实体 + dto + service + controller + module）
2. **注册模块**：在 [app.module.ts](file:///g:/project/nestjs-api/src/app.module.ts) imports 数组添加 `AppModule`
3. **快码种子**：新建 `sql/app-type-quickcode.sql` 并执行
4. **前端 API**：新建 `src/api/app.api.ts`
5. **前端页面**：新建 `src/pages/admin/app/app.config.tsx` + `app.subpage.tsx` + `app-version.config.tsx`
6. **菜单 SQL**：新建 `sql/app-menu.sql` 并执行（含角色分配）
7. **编译验证**：后端 `npx tsc --noEmit -p tsconfig.build.json`；前端 `npx tsc --noEmit -p tsconfig.app.json`

## 验证方式

1. 重启 NestJS（`synchronize` 自动建 `app` / `app_version` 表）
2. 执行快码种子 SQL 和菜单 SQL
3. 刷新 vite-react-admin，左侧「系统管理」下出现「应用管理」
4. 新建应用：填名称/编码、选类型(app)、上传图标 → 保存 → 列表显示带图标
5. 点「版本管理」→ 发布新版本：填版本号 1.0.0、上传 apk 包文件 → 保存 → 版本列表显示
6. 再发布一个 h5 应用 + 版本（填 accessUrl 不传包）→ 验证两种模式都通
7. 验证图标地址为 `/api/file/perm-stream/:id`（不暴露 /static/），且访问计数递增

## 不在本次范围

- 版本灰度发布、强制更新等高级特性
- 应用统计（下载量）— 当前仅文件模块有 accessCount
- 删除应用时级联清理物理文件（文件由文件模块管理，应用删除仅软删记录）
