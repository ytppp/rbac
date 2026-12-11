# 行迹 Tracemark

行迹是一个记录旅行的内容社区：用地图串起行程，用照片收藏沿途风景。仓库同时包含完整的管理后台与 RBAC 权限体系。

一个仓库包含四个并列模块、一套端到端测试：

| 模块        | 说明         | 技术栈                                              |
| --------- | ---------- | ------------------------------------------------ |
| `api/`    | 后端接口服务     | Ruby on Rails 7.1（API 模式）+ PostgreSQL + Redis + Sidekiq |
| `admin/`  | 管理后台       | Vue 3 + Element Plus + Vite                       |
| `app/`    | 面向用户的内容社区  | Nuxt 4                                           |
| `mobile/` | 社区端移动 App  | Flutter（Android + iOS 一套代码）                     |
| `e2e/`    | 关键链路端到端测试  | Playwright                                       |

权限模型是标准的 **用户 → 角色 → 权限** 三级 RBAC，权限同时覆盖 **菜单级**（前端动态路由与侧边栏）和 **按钮级 / 接口级**（后端接口校验）。

***

## 一、技术栈

| 模块     | 技术                                                                                                  |
| ------ | --------------------------------------------------------------------------------------------------- |
| api    | Ruby 3.3 / Rails 7.1（`--api`）/ PostgreSQL 14+ / Redis / Sidekiq / JWT（`jwt` gem）/ `bcrypt` / WebAuthn（Passkey）/ Kaminari |
| admin  | Vue 3.5 / Vite 5 / TypeScript / Pinia / Vue Router 4 / Element Plus 2.8 / Axios / `@simplewebauthn/browser` |
| app    | Nuxt 4 / Vue 3 / TypeScript / Pinia / `@nuxtjs/i18n` / UnoCSS                                           |
| mobile | Flutter 3.4+ / Dart 3.4+                                                                             |
| e2e    | Playwright（TypeScript）                                                                               |
| 运行     | Docker Compose（`postgres:16-alpine` + `redis:7-alpine` + `ruby:3.3.5-slim` + `node:20-alpine`）          |

***

## 二、目录结构

```
.
├── api/                         # Rails API 服务
│   ├── app/
│   │   ├── controllers/api/v1/  # 接口层（含面向 app / mobile 的公开接口）
│   │   ├── models/              # 领域模型
│   │   ├── serializers/         # 响应序列化（纯 Ruby，无额外依赖）
│   │   ├── services/            # JsonWebToken 等
│   │   └── errors/              # AuthError / ForbiddenError
│   ├── config/                  # Rails 配置、路由、CORS
│   ├── db/migrate/              # 建表迁移
│   ├── db/seeds.rb              # 初始化权限树 / 角色 / 账号 / 社区内容
│   ├── spec/                    # RSpec 请求与模型测试
│   ├── Dockerfile               # ruby:3.3.5-slim 镜像
│   └── docker/entrypoint.sh     # 等待 DB → 迁移 → seed → 启动
│
├── admin/                       # 管理后台（Vue 3 SPA）
│   ├── src/
│   │   ├── api/                 # 接口封装
│   │   ├── router/              # 静态路由 + 动态路由生成 + 守卫
│   │   ├── stores/              # Pinia：user（身份/权限码）、permission（菜单/路由）
│   │   ├── directives/          # v-perm 按钮级权限指令
│   │   ├── layout/              # 布局、侧边栏、顶栏
│   │   └── views/               # 页面
│   ├── vite.config.ts           # 开发代理 /api -> localhost:3000
│   └── Dockerfile               # node:20-alpine 镜像
│
├── app/                         # 内容社区（Nuxt 4）
│   ├── app.vue                  # 根组件：顶栏 + 页面出口
│   ├── pages/                   # 首页 / 详情 / 搜索 / 频道 / 标签 / 作者 / 通知 / 登录注册 / 个人中心 / 安全 / 条款
│   ├── components/              # app-header、note-card、note-comments、note-map 等
│   ├── composables/             # useNotes / useAuth / useFeed / useNotifications 等数据与状态
│   ├── layouts/                 # 页面布局
│   ├── utils/                   # 格式化、Markdown、高德地图封装
│   ├── i18n/                    # 中英文案（locales/zh-CN.json、en-US.json）
│   ├── assets/css/main.css      # 全局样式（含瀑布流布局）
│   ├── nuxt.config.ts           # runtimeConfig 中配置 api 地址
│   └── Dockerfile               # node:20-alpine 镜像
│
├── mobile/                      # 社区端移动 App（Flutter）
│   ├── lib/
│   │   ├── core/                # 接口地址、主题等基础设施
│   │   ├── data/                # 接口封装（认证 / 内容 / 个人中心）
│   │   ├── models/              # 数据模型
│   │   ├── state/               # 全局状态
│   │   ├── widgets/             # 复用组件
│   │   └── pages/               # 页面（首页 / 详情 / 搜索 / 个人中心 ...）
│   ├── test/                    # Widget 测试
│   └── pubspec.yaml
│
├── e2e/                         # Playwright 端到端测试（tests/*.spec.ts）
├── deploy/                      # 生产部署：nginx 配置与备份脚本
├── docker-compose.yml           # db / redis / sidekiq / api / admin / app 六服务编排
├── docker-compose.prod.yml      # 生产编排（含 nginx 入口与镜像构建）
├── .env.example                 # 开发环境变量模板（复制为根目录 .env，后端与编排共用）
├── .env.production.example      # 生产环境变量模板
├── spec.md / roadmap.md / tasks.md  # 接口约定、规划与任务清单
└── README.md
```

***

## 三、数据模型

| 领域      | 表                                                                   | 说明                                                                 |
| ------- | ------------------------------------------------------------------- | ------------------------------------------------------------------ |
| 账号与权限   | `users` / `roles` / `permissions` / `user_roles` / `role_permissions` | 三级 RBAC；用户带状态、封禁 / 禁言、`token_version`；权限含菜单 / 按钮类型与路由信息             |
| 登录与会话   | `user_sessions` / `login_logs` / `security_events` / `webauthn_credentials` | 登录设备（`sid` + refresh 轮换）、登录日志与风控标记、安全活动流水、Passkey 凭证（两步验证） |
| 内容      | `notes` / `note_reviews` / `note_tags`                                | 内容含正文、多段行程、封面比例与审核状态（草稿 / 待审 / 已发布 / 驳回 / 下架 / 排期）、推荐 / 置顶 / 加精；审核流水留痕 |
| 互动      | `comments` / `comment_likes` / `note_likes` / `note_favorites`        | 评论（支持回复）、评论点赞、内容点赞与收藏                                              |
| 通知与举报   | `notifications` / `reports` / `announcements`                         | 站内通知（点赞 / 评论 / 审核结果 / 公告）、举报工单、公告与站内信                              |
| 运营      | `channels` / `tags` / `sensitive_words` / `media_assets`              | 频道与标签、敏感词库、图片素材库                                                  |
| 审计      | `admin_audit_logs`                                                   | 后台写操作审计：谁 / 何时 / 对什么对象 / 变更前后快照                                    |

### 权限码约定

采用 `模块:资源:操作` 三段式，与 `admin/src/views/` 目录一一对应：

```
system            菜单「系统管理」（目录节点，无 component）
system:user       菜单「用户管理」      -> views/system/user/index.vue
system:user:list  按钮「查询用户」
system:user:create / system:user:update / system:user:delete
```

- **菜单**（`type = 0`）会出现在侧边栏，并参与前端动态路由生成。
- **按钮**（`type = 1`）不生成路由，用于 `v-perm` 指令与后端 `authorize!` 校验。
- 角色若勾选了某个子菜单，前端提交时会一并提交其 **半选中的父级菜单**，否则父菜单不会出现在侧边栏（`admin/src/views/system/role/index.vue` 中已处理）。

### 超级管理员

`roles.code = 'super_admin'` 且 `built_in = true` 的角色为超级管理员，其成员会 **跳过全部权限校验**（`User#super_admin?`），并且该角色不可删除、不可改编码。

超管账号本身同样受保护：非超管即使持有 `system:user:update` / `system:user:delete`，也只能在列表中看到超管账号，不能编辑、禁用、重置密码或删除它（后端 `ensure_target_manageable!` 拦截，前端对应按钮置灰并提示「超级管理员账号仅超级管理员可操作」）。此外非超管不能把 `super_admin` 角色分配给任何人——`role_ids` 会被校验拒绝，`/roles/options` 也不会返回该角色，避免越权提权。

***

## 四、Docker 一键运行（推荐）

前置只有一条：本机已安装并 **启动** Docker Desktop（`docker info` 能正常返回即可），无需在宿主机安装 Ruby / Node / PostgreSQL。

### 1. 启动

```bash
cd tracemark
docker compose up -d --build
```

首次启动会自动完成：构建 api / admin / app 镜像 → 启动 PostgreSQL → 等数据库健康检查通过 → 执行 `db:prepare` 建库建表 → 执行 `db:seed` 灌入初始权限树、账号与社区内容 → 启动 Rails、Vite 与 Nuxt。

容器名统一以 `tracemark-` 开头：`tracemark-api`、`tracemark-admin`、`tracemark-app`、`tracemark-db`、`tracemark-redis`、`tracemark-sidekiq`。

跟踪启动进度：

```bash
docker compose logs -f
```

看到 `api` 输出 `权限初始化完成：… 个权限节点 / … 个角色 / … 个账号` 与 `内容初始化完成：… 条内容（已发布 … 条）/ … 个频道` 即为就绪（`db:seed` 是幂等的，重复启动不会产生重复数据）。演示内容里大部分直接发布（社区端可见），另有一小部分留成草稿 / 待审 / 驳回 / 下架 / 排期，方便在后台演示审核流程。

### 2. 访问地址

| 地址                      | 模块    | 说明                      |
| ----------------------- | ----- | ----------------------- |
| <http://localhost:5173> | admin | 管理后台（Vite Dev Server）   |
| <http://localhost:3001> | app   | 内容社区首页（Nuxt Dev Server） |
| <http://localhost:3000> | api   | 后端 API（`/api-docs` 为 Swagger UI）  |
| localhost:5432          | db    | PostgreSQL              |

### 3. 常用命令

```bash
docker compose ps                                     # 查看六个容器状态
docker compose logs -f api                            # 跟踪后端日志
docker compose logs -f app                            # 跟踪 app 日志
docker compose exec api bash                          # 进入后端容器
docker compose exec api ruby bin/rails console        # Rails 控制台
docker compose exec api ruby bin/rails db:seed        # 重新灌入种子数据（含社区内容）
docker compose exec api bundle exec rake sessions:cleanup  # 清理已失效的登录会话（建议每日执行）
docker compose exec api bundle exec rake security_events:cleanup  # 清理 90 天前的安全活动流水（建议每日执行）
docker compose exec api bundle exec rake notes:sanitize_sections  # 净化历史笔记正文 HTML（升级后执行一次，可重复）
docker compose exec db psql -U postgres -d tracemark_development   # 直连数据库
docker compose restart api                            # 重启某个服务
docker compose down                                   # 停止并删除容器（数据库数据保留）
docker compose down -v                                # 停止并删除容器 + 数据卷（数据清空）
```

### 4. 环境变量

根目录 `.env.example` 复制为 `.env` 即可覆盖默认值，`docker compose` 与本地 Rails 都会读取（生产模板见 `.env.production.example`）：

```ini
DB_USER=postgres
DB_PASSWORD=postgres
DB_NAME=tracemark_development
DB_PORT_PUBLISHED=5432            # 宿主机映射端口，本机 5432 被占用时改这一项
JWT_SECRET=dev-only-secret-please-change-in-production-32chars
```

各模块单独需要的变量写在 `docker-compose.yml` 里：admin 用 `VITE_PROXY_TARGET` 指向 `api:3000`，app 用 `NUXT_API_SERVER_BASE` / `NUXT_PUBLIC_API_BASE` 区分服务端与浏览器要访问的 api 地址。

### 5. 实现要点

- `./api`、`./admin`、`./app` 以 **绑定挂载** 方式进入容器，改代码即时生效（Rails 开发模式自动 reload + Vite / Nuxt HMR）。
- 两个 Node 模块的 `node_modules` 各自放在命名卷（`admin_node_modules` / `app_node_modules`）中，避免宿主机与容器的依赖互相污染；后端 `bundle` 路径同理。
- 两个 Node 镜像都设置 `CHOKIDAR_USEPOLLING=true`，并在 Vite / Nuxt 配置里开启 `watch.usePolling`，解决 Windows 挂载目录下文件变更事件不触发的问题。
- Windows 挂载进容器的文件 **没有可执行位**，所以 `entrypoint.sh` 中统一用 `ruby bin/rails ...` 而非 `bin/rails ...`。
- `api/tmp/pids/server.pid` 位于绑定挂载目录中，容器被强制重启（崩溃、`docker kill`）时该文件会残留在宿主机；而容器内 Puma 的 PID 恒为 `1`，残留文件会让 Puma 误判「已有实例在运行」而拒绝启动，进而形成 `exited with code 1 (restarting)` 循环。因此 `entrypoint.sh` 在启动前会执行 `rm -f tmp/pids/server.pid`。
- `api/Gemfile` 将 `json` 锁定在 `~> 2.7`：`json 3.x` 移除了 `quirks_mode` 关键字，与 Rails 7.1 的 JSON 编码不兼容，会导致所有 JSON 响应 500。
- 若拉取官方镜像缓慢，可在 Docker Desktop 的 `settings.json` 中配置 `registry-mirrors`，或先 `docker pull` 加速镜像后再 `docker tag` 为 `ruby:3.3.5-slim` / `node:20-alpine` / `postgres:16-alpine` 通用标签。
- 每次登录都会在 `user_sessions` 落一条记录（JWT 带 `sid`，用于个人中心的登录设备管理）。已撤销会话保留 30 天便于追查，超过 refresh 有效期（默认 7 天）没有任何请求的会话也会被淘汰，生产环境建议用 cron 每天跑一次 `rake sessions:cleanup` 与 `rake security_events:cleanup`（后者清理 90 天前的安全活动流水）。

***

## 五、本地启动步骤（不使用 Docker）

### 1. 后端 api

前置：Ruby 3.3+、PostgreSQL 已启动。

```bash
cd api

# 安装依赖
bundle install

# 配置环境变量（可选，不配置则使用 database.yml 中的默认值）
# 模板在仓库根目录，Rails 启动时会自动读取根目录的 .env
cp ../.env.example ../.env

# 建库、建表、灌入初始权限与账号
bin/rails db:create
bin/rails db:migrate
bin/rails db:seed

# 启动（默认 http://localhost:3000）
bin/rails server
```

`.env` 关键项（根目录）：

```ini
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=postgres
JWT_SECRET=dev-only-secret-please-change-in-production-32chars   # 生产环境必须替换
JWT_ACCESS_EXPIRE_HOURS=2
JWT_REFRESH_EXPIRE_DAYS=7
CORS_ORIGINS=http://localhost:5173,http://localhost:3001   # admin 与 app 都要放行
```

前端（app / admin）不再保存任何 Key：高德地图 Key 统一放在根目录 `.env`（`AMAP_KEY` / `AMAP_SECURITY_JS_CODE`），Docker 开发由 compose 注入；非 Docker 本地开发时 `export` 这两个变量再启动即可。`admin/.env.development` 只保留 `VITE_API_BASE_URL` / `VITE_APP_TITLE` 这类非敏感项。

### 2. 管理后台 admin

前置：Node.js 18+。

```bash
cd admin

npm install
npm run dev        # http://localhost:5173
```

开发环境已在 `vite.config.ts` 中将 `/api` 代理到 `http://localhost:3000`，因此无需处理跨域。
生产构建：`npm run build`（产物在 `admin/dist`）。

### 3. 内容社区 app

前置：Node.js 18+。

```bash
cd app

npm install
npm run dev        # http://localhost:3000，容器里映射到宿主机的 3001
```

app 是直接（非代理）访问 api 的，默认地址 `http://localhost:3000/api/v1`，可用环境变量覆盖：

```bash
NUXT_API_SERVER_BASE=http://localhost:3000/api/v1 \
NUXT_PUBLIC_API_BASE=http://localhost:3000/api/v1 \
npm run dev
```

生产构建：`npm run build`，产物在 `app/.output`。

### 4. 社区端移动 App mobile

前置：Flutter 3.4+（`flutter doctor` 通过）。

```bash
cd mobile
flutter pub get
# Android 模拟器访问宿主机用 10.0.2.2；iOS 模拟器用 localhost；真机换成电脑的局域网 IP
flutter run --dart-define=API_BASE=http://10.0.2.2:3000/api/v1
```

`API_BASE` 不传时默认取 `http://localhost:3000/api/v1`。静态检查与测试：`flutter analyze`、`flutter test`。

### 5. 默认账号

| 账号                    | 密码               | 角色    | 权限范围               |
| --------------------- | ---------------- | ----- | ------------------ |
| `admin@example.com`   | `Admin@123456`   | 超级管理员 | 全部权限，跳过校验          |
| `manager@example.com` | `Manager@123456` | 用户管理员 | 仅用户管理的查询 / 新增 / 编辑 |

> 用 `manager` 登录可以直观看到菜单裁剪、按钮隐藏和接口 403 的效果。

***

## 六、接口一览

所有接口前缀 `/api/v1`。表中标注「公开」的接口无需登录，其余均需携带请求头 `Authorization: Bearer <token>`。

### 内容（app 模块，公开）

| 方法  | 路径       | 说明                                                             | 所需权限 |
| --- | -------- | -------------------------------------------------------------- | ---- |
| GET | `/notes` | 内容列表，按`sort` 升序；支持 `channel` / `keyword` / `page` / `per_page` | 公开   |

响应同时带上频道列表，前端一次请求就能渲染频道栏：

```json
{
  "items": [
    {
      "id": 1,
      "title": "夏日清爽穿搭｜白衬衫 + 直筒牛仔，通勤也能很松弛",
      "cover": "https://.../text_to_image?prompt=...&image_size=portrait_4_3",
      "cover_ratio": 0.75,
      "author": "穿搭日记",
      "avatar_color": "#ff6b6b",
      "likes": 12000,
      "channel": "穿搭"
    }
  ],
  "channels": ["推荐", "穿搭", "美食", "..."],
  "meta": { "page": 1, "per_page": 10, "total": 18, "total_pages": 2 }
}
```

- `channels` 的第一项 `推荐` 是 **虚拟频道**，等价于不做频道过滤（`channel=推荐` 或留空都返回全部）。
- `keyword` 会同时匹配标题、作者和频道名。
- `cover_ratio` 是封面宽高比，前端在图片加载前用它占位，避免瀑布流抖动。

### 认证

| 方法     | 路径             | 说明                     | 所需权限 |
| ------ | -------------- | ---------------------- | ---- |
| POST   | `/auth/register` | 社区端注册，创建账号并直接签发 token | 公开 |
| POST   | `/auth/login`  | 登录，返回 token + 用户 + 权限码 | 公开   |
| POST   | `/auth/refresh` | 用 refresh token 轮换新 token | 公开（凭 refresh） |
| POST   | `/auth/password/forgot` | 发送找回密码邮件 | 公开 |
| POST   | `/auth/password/reset` | 凭邮件 token 设置新密码 | 公开 |
| DELETE | `/auth/logout` | 登出（吊销当前设备会话）         | 登录即可 |
| GET    | `/auth/me`     | 当前用户信息 + 权限码           | 登录即可 |
| GET    | `/menus`       | 当前用户可见的菜单树             | 登录即可 |
| POST   | `/auth/passkey/options` | 下发 Passkey 挑战：带 `email` 是免密登录，带 `otp_token` 是两步验证 | 公开 |
| POST   | `/auth/passkey/verify` | 校验 Passkey 断言并签发 token（两步验证需一并回传 `otp_token`） | 公开 |

### 用户

| 方法     | 路径                    | 说明                                      | 所需权限                 |
| ------ | --------------------- | --------------------------------------- | -------------------- |
| GET    | `/users`              | 分页列表，支持`keyword` / `status` / `role_id` | `system:user:list`   |
| GET    | `/users/:id`          | 详情                                      | `system:user:list`   |
| POST   | `/users`              | 新增                                      | `system:user:create` |
| PATCH  | `/users/:id`          | 编辑（含角色分配`role_ids`）                     | `system:user:update` |
| PATCH  | `/users/:id/status`   | 启用 / 禁用                                 | `system:user:update` |
| PATCH  | `/users/:id/password` | 管理员重置密码                                 | `system:user:update` |
| PATCH  | `/users/:id/passkeys/reset` | 重置该账号的两步验证（解绑全部 Passkey，设备丢失兜底） | `system:user:update` |
| DELETE | `/users/:id`          | 删除                                      | `system:user:delete` |

### 角色

| 方法     | 路径               | 说明                    | 所需权限                                    |
| ------ | ---------------- | --------------------- | --------------------------------------- |
| GET    | `/roles`         | 分页列表                  | `system:role:list`                      |
| GET    | `/roles/options` | 下拉选项（非超管不返回超管角色）      | `system:role:list` 或 `system:user:list` |
| GET    | `/roles/:id`     | 详情（含`permission_ids`） | `system:role:list`                      |
| POST   | `/roles`         | 新增（含`permission_ids`） | `system:role:create`                    |
| PATCH  | `/roles/:id`     | 编辑（含`permission_ids`） | `system:role:update`                    |
| DELETE | `/roles/:id`     | 删除                    | `system:role:delete`                    |

### 权限

| 方法     | 路径                     | 说明                                    | 所需权限                                          |
| ------ | ---------------------- | ------------------------------------- | --------------------------------------------- |
| GET    | `/permissions`         | 树形列表；`flat=true` 或带 `keyword` 时返回平铺列表 | `system:permission:list`                      |
| GET    | `/permissions/options` | 上级菜单下拉数据                              | `system:permission:list` 或 `system:role:list` |
| POST   | `/permissions`         | 新增                                    | `system:permission:create`                    |
| PATCH  | `/permissions/:id`     | 编辑                                    | `system:permission:update`                    |
| DELETE | `/permissions/:id`     | 删除（有子节点或已被角色引用时拒绝）                    | `system:permission:delete`                    |

### 个人中心

| 方法    | 路径                  | 说明                |
| ----- | ------------------- | ----------------- |
| GET   | `/profile`          | 当前用户资料 + 角色 + 权限码 |
| PATCH | `/profile`          | 修改昵称 / 邮箱         |
| PATCH | `/profile/password` | 修改密码（需校验当前密码）     |
| POST / DELETE | `/profile/avatar` | 上传 / 删除头像 |
| GET   | `/profile/sessions` | 在线登录设备列表，标记当前设备   |
| DELETE | `/profile/sessions/:id` | 下线指定设备（对应 token 立即失效） |
| DELETE | `/profile/sessions` | 下线除当前设备外的全部设备     |
| GET   | `/profile/security_events` | 最近安全活动时间线（登录 / 改密 / 强认证变更），支持 `page` / `per_page` |
| GET   | `/profile/passkeys` | 已绑定的 Passkey 设备列表（含上限）；绑定即开启两步验证 |
| POST  | `/profile/passkeys/options` | 生成 Passkey 注册挑战 |
| POST  | `/profile/passkeys` | 校验注册断言并落库 |
| DELETE | `/profile/passkeys/:id` | 解绑 Passkey 设备 |

### 登录日志

| 方法    | 路径                            | 说明                            | 所需权限                  |
| ----- | ----------------------------- | ----------------------------- | --------------------- |
| GET   | `/login_logs`                 | 登录日志（含异常标记），支持分页与搜索            | `system:login_log:list` |
| PATCH | `/login_logs/:id/handle`      | 标记该条异常已处理                     | `system:login_log:list` |
| PATCH | `/login_logs/handle_all`      | 一键标记全部异常已处理                   | `system:login_log:list` |
| DELETE | `/login_logs/:id/session`    | 下线该次登录对应的设备                   | `system:login_log:list` |

### 社区互动（app / mobile）

| 方法    | 路径                        | 说明                              | 所需权限 |
| ----- | ------------------------- | ------------------------------- | ---- |
| GET   | `/notes/:id`              | 内容详情（正文、多段行程、图片、作者）            | 公开   |
| POST / DELETE | `/notes/:id/like` / `/notes/:id/unlike` | 点赞 / 取消点赞            | 登录   |
| POST / DELETE | `/notes/:id/favorite` / `/notes/:id/unfavorite` | 收藏 / 取消收藏        | 登录   |
| GET / POST | `/notes/:note_id/comments` | 评论列表 / 发表评论（支持回复）              | 公开 / 登录 |
| DELETE | `/comments/:id`           | 删除自己的评论                         | 登录   |
| POST / DELETE | `/comments/:id/like` / `/unlike` | 评论点赞 / 取消点赞              | 登录   |
| GET   | `/me/notes` / `/me/favorites` / `/me/likes` | 我发布的 / 我收藏的 / 我点赞的   | 登录   |
| GET   | `/me/notes/:id/reviews`   | 作者侧查看自己内容的审核历史（审核人脱敏）            | 登录   |
| GET   | `/authors/:id`            | 作者主页                            | 公开   |
| GET   | `/tags` / `/channels`     | 标签列表 / 启用中的频道列表                  | 公开   |
| POST  | `/notes/:id/reports` / `/comments/:id/reports` | 举报内容 / 举报评论        | 登录   |
| GET   | `/notifications`          | 站内通知列表                          | 登录   |
| PATCH | `/notifications/:id/read` / `/notifications/read_all` | 单条 / 全部标记已读       | 登录   |

### 管理后台（内容与运营）

统一前缀 `/admin`，按权限码校验：

| 方法    | 路径                                  | 说明                             | 所需权限 |
| ----- | ----------------------------------- | ------------------------------ | ---- |
| GET   | `/admin/dashboard/stats`            | 首页数据看板                         | 登录   |
| GET / POST / PATCH / DELETE | `/admin/notes` | 内容列表 / 新增 / 编辑 / 删除（作者默认只见自己的） | `content:note:*` |
| POST  | `/admin/notes/batch`                | 批量下架 / 删除 / 改频道                 | `content:note:*` |
| POST  | `/admin/notes/:id/submit` / `withdraw` | 提交审核 / 撤回                    | `content:note:*` |
| GET   | `/admin/notes/:id/reviews`          | 审核历史（审核侧看全量，作者侧脱敏）              | `content:note:*` |
| PATCH | `/admin/notes/:id/flags`            | 推荐 / 置顶 / 加精                    | `content:note:*` |
| GET   | `/admin/reviews` / `/admin/reviews/stats` | 审核队列与统计                  | `content:review:*` |
| POST  | `/admin/reviews/:id/approve` / `reject` / `batch` | 通过 / 驳回 / 批量处理      | `content:review:*` |
| GET / POST / PATCH / DELETE | `/admin/tags` | 标签维护                    | `content:tag:*` |
| GET / POST / PATCH | `/admin/channels`（含 `/status`） | 频道改名 / 排序 / 配图标 / 下线  | `content:channel:*` |
| GET / POST | `/admin/announcements`（含 `/users`） | 公告与站内信                      | `content:announcement:*` |
| GET / POST / PATCH / DELETE | `/admin/sensitive_words` | 敏感词库                    | `content:sensitive_word:*` |
| GET / PATCH | `/admin/reports`                  | 举报列表 / 处理                     | `content:report:*` |
| GET   | `/admin/audit_logs`                 | 操作审计日志（只读）                     | `system:audit:list` |
| GET   | `/admin/exports/users` / `notes` / `reports` | 运营数据 CSV 导出              | `system:export:*` |
| GET / POST / DELETE | `/admin/note_images`（含 `presign` / `confirm` / `batch`） | 图片直传与素材库 | `content:note:*` |

### 响应约定

- 成功：直接返回业务数据；列表统一为 `{ items: [...], meta: { page, per_page, total, total_pages } }`
- 失败：HTTP 状态码 + `{ "error": "错误描述" }`，字段级校验失败时附带 `details`
- `401` 未登录 / token 失效，前端拦截器会自动清理 token 并跳转登录页
- `403` 已登录但缺少权限，错误信息中会列出所需权限码
- `422` 参数校验失败

***

## 七、管理后台的权限机制

1. **登录**：`stores/user.ts` 保存 token，并记录后端返回的 `permissions`（权限码数组）与 `roles`。
2. **动态路由**：路由守卫 `router/guard.ts` 在首次进入时调用 `/menus` 拿到菜单树，由 `router/dynamic.ts` 转换为路由记录后 `router.addRoute` 注册，兜底 404 路由在动态路由之后注册。
3. **侧边栏**：`layout/components/SidebarItem.vue` 递归渲染菜单树，`icon` 字段直接对应全局注册的 Element Plus 图标名。
4. **按钮级权限**：
   ```vue
   <el-button v-perm="'system:user:create'">新增</el-button>
   <el-button v-perm="['system:user:update', 'system:user:delete']">批量操作</el-button>
   ```
   不满足权限时元素会从 DOM 中移除。
5. **接口级权限**：后端 `Api::V1::BaseController#authorize!(*codes)` 按权限码校验，前端的按钮隐藏只是体验优化，真正的安全边界在后端。

***

## 八、内容社区 app

`app/` 是一个独立的 Nuxt 4 应用，入口 `/` 直接就是内容首页，与管理后台互不影响。内置中英双语（`@nuxtjs/i18n`），顶栏可切换语言与深浅色主题。

主要页面：

| 路径                 | 说明                                            |
| ------------------ | --------------------------------------------- |
| `/`                | 首页：频道栏 + 瀑布流                                  |
| `/explore/:id`     | 内容详情：正文、多段行程与地图、图集、评论、点赞 / 收藏 / 举报              |
| `/search`          | 搜索结果                                          |
| `/channel/:name` / `/tag/:name` | 频道页 / 标签页                          |
| `/author/:id`      | 作者主页（发布的内容与统计）                              |
| `/notifications`   | 站内通知                                          |
| `/login` / `/register` / `/forgot-password` / `/reset-password` | 登录、注册与找回密码 |
| `/profile`         | 个人中心：资料、我发布的 / 收藏 / 点赞                          |
| `/security`        | 账号安全：登录设备（可单台下线 / 全部下线）与最近安全活动                |
| `/terms` / `/privacy` | 服务条款与隐私政策                                   |

### 首页形态

- **顶栏**：品牌标、搜索框、发布入口，`position: sticky` 吸顶。
- **频道栏**：`推荐 / 穿搭 / 美食 / 彩妆 / 旅行 / 家居 / 健身 / 读书 / 萌宠 / 好物`，数据来自接口返回的 `channels`。
- **瀑布流**：CSS 多列（`column-count` + `break-inside: avoid`）实现，卡片高度随封面比例自然错落；按 1500 / 1100 / 760 三档断点切换 5 / 4 / 3 / 2 列。
- **卡片**：封面、两行标题、作者头像（取昵称首字 + `avatar_color`）、点赞数（超过 1 万折算成 `1.2万`），点击红心可切换点赞态。

### 数据来源

内容全部来自 api 的公开接口 `GET /api/v1/notes`，19 条种子数据在 `api/db/seeds.rb` 末尾的「内容社区」段落维护，改完执行：

```bash
docker compose exec api ruby bin/rails db:seed
```

请求分两条路径，由 `app/composables/useApi.ts` 按环境选择：

| 场景          | 地址                             | 说明                                  |
| ----------- | ------------------------------ | ----------------------------------- |
| SSR 首次直出    | `http://api:3000/api/v1`       | 容器内网直连 api 服务，不经过浏览器                |
| 浏览器切频道 / 搜索 | `http://localhost:3000/api/v1` | 直连 api，跨域由后端的`CORS_ORIGINS` 放行 3001 |

两个地址来自 `nuxt.config.ts` 的 `runtimeConfig.apiServerBase` / `runtimeConfig.public.apiBase`，可分别用 `NUXT_API_SERVER_BASE` / `NUXT_PUBLIC_API_BASE` 覆盖（`docker-compose.yml` 里已设好）。

### 筛选与搜索

频道和关键词都交给后端过滤，前端只负责传参：

- 切频道 → 请求带 `channel`，`推荐` 由后端识别为「不过滤」
- 输入搜索词 → 防抖 300ms 后才发请求，避免每敲一个字打一次接口
- 请求中瀑布流会轻微变淡；无结果展示空状态；接口不可用时提示「内容加载失败」

> 点赞 / 收藏 / 评论都已有写接口，未登录时会引导到登录页；数量与状态以服务端返回为准，刷新不会还原。

***

## 九、扩展一个新模块

以「订单管理」为例（管理后台侧）：

1. 在「权限管理」页面新增权限节点：
   | 名称   | 编码                  | 类型 | 路由地址          | 组件路径               | 上级   |
   | ---- | ------------------- | -- | ------------- | ------------------ | ---- |
   | 订单管理 | `order`             | 菜单 | `/order`      | （留空，目录节点）          | 无    |
   | 订单列表 | `order:list`        | 菜单 | `/order/list` | `order/list/index` | 订单管理 |
   | 查询订单 | `order:list:view`   | 按钮 | -             | -                  | 订单列表 |
   | 取消订单 | `order:list:cancel` | 按钮 | -             | -                  | 订单列表 |
   > 组件路径是相对 `admin/src/views/` 的路径（不含 `.vue`）。
2. 在 `admin/src/views/order/list/index.vue` 创建页面组件（无需改动路由文件）。
3. 在「角色管理」中把新权限勾选给对应角色，重新登录即可看到菜单。

后端新增业务接口时，在控制器中调用 `authorize!("order:list:cancel")` 即可完成接口级鉴权。

***

## 十、测试

```bash
cd api
bin/rails db:test:prepare
bundle exec rubocop   # 代码检查：存量问题在 .rubocop_todo.yml 基线下豁免，新增代码必须通过
bundle exec rspec
```

Docker 环境下执行（注意 `RAILS_ENV` 要用 `docker compose exec -e` 传，写在 `sh -c "..."` 里的 `VAR=x cmd1 && cmd2` 只对第一条命令生效）：

```bash
docker compose exec -e RAILS_ENV=test api bundle exec rspec
```

已包含：登录成功 / 密码错误 / 账号禁用、无 token 访问、权限码校验通过 / 403、超级管理员旁路、超管账号保护与越权提权拦截、Passkey 两步验证、会话轮换与下线，以及内容接口的公开访问、字段契约、频道过滤、关键词搜索与排序等用例。当前基线：`336 examples, 0 failures`，`rubocop` 0 offense。

其余模块的检查命令：

```bash
# 管理后台
cd admin
npm run lint && npm run type-check && npm run build

# 内容社区
cd app
npm run lint && npm run typecheck

# 移动端
cd mobile
flutter analyze && flutter test

# 端到端（需先启动 api / admin / app，默认读 API_BASE_URL / APP_BASE_URL）
cd e2e
npm test
```

## 十一、两步验证（Passkey）

管理后台账号的强认证方式，在「个人中心 → 账号安全」自助管理；社区端（app）不提供配置入口，只在「账号安全」页展示这些操作留下的安全活动记录。它只影响**登录那一步**，登录成功后签发的仍是同一套 access / refresh token，退出登录、下线其他设备、`token_version` 递增等会话机制完全一致。

两步验证直接由 Passkey（WebAuthn）承担：绑定过设备凭证的账号即视为「已开启」，私钥保存在设备里，验签时由系统指纹 / 人脸 / PIN 解锁，不再需要验证器 App 和 6 位动态码。

**开启 = 绑定 Passkey**：个人中心 →「两步验证（Passkey）」→「绑定新设备」→ 浏览器弹出系统验证 → 给设备起名 → 落库。单账号最多绑 5 个。绑定 / 解绑都会发邮件并记录 `passkey_add` / `passkey_remove`。

**登录（两步验证）**：登录请求带 `client=admin` 且账号已绑定 Passkey 时，后端不直接发 token，而是返回 `{ otp_required: true, method: "passkey", otp_token }`（默认 5 分钟，`OTP_TOKEN_MINUTES` 可调）；登录页随即拉起系统验签弹窗，验签通过后把 `credential` + `challenge_token` + `otp_token` 提交给 `/auth/passkey/verify` 才签发 token，安全活动记为「两步验证登录」。

**免密登录**：登录页也可直接点「使用 Passkey 登录」→ 填邮箱 → 验签 → 换 token（不带 `otp_token`），安全活动记为「Passkey 登录」。

**关闭 = 解绑全部设备**：解绑最后一个 Passkey 后不再要求第二步，密码登录始终保留，不会把账号锁死。

细节：

- 挑战放在签名票据里（`WebauthnChallenge`），服务端不存状态，5 分钟有效；注册与登录用途分开，票据不能混用。
- `sign_count` 必须单调递增，用于识别被克隆的认证器；一致性校验失败会记一条登录失败日志。
- 挑战与验签都有限流兜住暴力尝试（按 IP 10 次 / 1 分钟）；登录票据里带 `ver`，改密 / 封禁后尚未完成的验证流程立即作废。
- 解绑 Passkey 后挑战通道随之关闭，手里还没用完的票据也不能再换 token。
- 设备丢失：管理员在「用户管理」点「重置两步验证」（`PATCH /users/:id/passkeys/reset`），会解绑该账号全部 Passkey 并通知本人，之后只校验密码。
- 与 TOTP 相比：不用装 App、不用抄码，凭证与域名绑定，天然抗钓鱼；代价是设备或浏览器必须支持 WebAuthn。

### 环境变量与强制策略

```ini
OTP_ENABLED=true                    # 两步验证总开关，默认等于 Rails.env.production?，开发 / 测试不启用
OTP_TOKEN_MINUTES=5                 # 登录挑战票据有效期
WEBAUTHN_RP_NAME=行迹
WEBAUTHN_RP_ID=admin.example.com    # 必须是允许来源域名的后缀
WEBAUTHN_ORIGINS=https://admin.example.com   # 逗号分隔，可写多个
```

- `OTP_ENABLED` 打开后，**高权限账号**（超管或持有 `system:*` 权限）未绑定 Passkey 时，除绑定所必需的白名单接口外一律返回 403（`STRONG_AUTH_ALLOWED_ACTIONS`），登录后会直接被引导到个人中心完成绑定。
- `WEBAUTHN_ORIGINS` / `WEBAUTHN_RP_ID` 必须与后台实际访问域名一致，否则浏览器会因来源不匹配拒绝调用；开发默认只允许 `http://localhost:5173` 与 `http://127.0.0.1:5173`。
- Passkey 要求安全上下文：生产必须 https（`localhost` 例外）。

e2e（[`security.spec.ts`](e2e/tests/security.spec.ts)）覆盖 Passkey 绑定入口与管理员重置兜底；完整验签链路需要浏览器虚拟认证器，由 rspec（`webauthn_spec` / `two_factor_spec`）覆盖。

## 十二、生产部署清单

### 1. 前置条件

- 宿主机安装 Docker 与 Compose；两个对外域名（主站 / 后台）已解析。
- TLS 与反向代理由宿主机 nginx 或 Caddy 终止，转发的内网地址固定为：
  - `/` → `127.0.0.1:3001`（社区端 SSR）
  - `/api`、`/uploads` → `127.0.0.1:3000`（Rails）
  - 后台域名 → `127.0.0.1:8080`（管理端静态站）

### 2. 首次部署

```bash
cp .env.production.example .env.production   # 填真实值，该文件不入库
docker compose -f docker-compose.prod.yml --env-file .env.production up -d --build
docker compose -f docker-compose.prod.yml ps  # 所有服务应为 healthy
curl -fsS http://127.0.0.1:3000/health        # 返回 200 即通过
```

`api` 容器启动时会自动执行 `db:prepare` 与幂等的 `db:seed`（`RUN_SEEDS=1`），无需手工迁移。

必填项检查：

- `SECRET_KEY_BASE`（`openssl rand -hex 64`）、`JWT_SECRET`（`openssl rand -hex 32`）、`DB_PASSWORD`、`REDIS_PASSWORD`
  - `SECRET_KEY_BASE` / `JWT_SECRET` 留空、仍是 `please-change-me` 或长度不足 32 位时，`api` 容器会直接启动失败并给出提示（启动自检，不是警告）
- `ADMIN_EMAIL` / `ADMIN_PASSWORD`（留空则不创建超管；首次登录后立即改密）
- `OTP_ENABLED=true`，并确认 `WEBAUTHN_ORIGINS` / `WEBAUTHN_RP_ID` 与实际后台域名一致
- `CORS_ORIGINS`、`PUBLIC_API_ORIGIN`、`PUBLIC_UPLOAD_BASE`、`SITE_BASE`、`ADMIN_BASE`
- `SMTP_*` 与 `MAIL_FROM`：未配置时邮件只写容器内 `tmp/mails`，不会真正发出
- `UPLOAD_DRIVER=s3` 时补齐 `S3_*`，并在存储桶上配置 CORS（允许 `PUT`，来源为后台与主站域名）

上线后先做两件事：超管登录 → 个人中心绑定 Passkey（即开启两步验证）；用「忘记密码」走一遍真实收信。

### 3. 定时任务（宿主机 crontab）

```bash
# 每 5 分钟探活：队列积压或接口异常时写告警并返回非 0
*/5 * * * * cd /opt/tracemark && docker compose -f docker-compose.prod.yml exec -T api bundle exec rake health:monitor
# 每日清理失效会话与过期安全流水
15 3 * * * cd /opt/tracemark && docker compose -f docker-compose.prod.yml exec -T api bundle exec rake sessions:cleanup
20 3 * * * cd /opt/tracemark && docker compose -f docker-compose.prod.yml exec -T api bundle exec rake security_events:cleanup
```

建议把输出重定向到日志文件，便于回溯任务是否真的执行。

### 4. 上线检查与回滚

- 安全：确认 https 跳转、`/health` 已接入监控、`.env.production` 权限收紧、初始密码已修改。
- 数据：`pg_dump` 每日备份数据库，`uploads_data` 卷与对象存储桶按保留策略备份。
- 图片迁移：本地图片转对象存储前先执行 `DRY_RUN=true` 演练，确认数量后再实跑 `rake uploads:migrate_to_s3`。
- 回滚：镜像 tag 用 commit sha（`IMAGE_TAG`），回滚时改回上一个 tag 重新 `up -d`；数据库迁移不可自动回退，涉及结构变更前先备份。

## 十三、常见问题

### 1. 新增 gem 后接口报「uninitialized constant」

现象：`bundle install` 之后 `rspec` 全绿，但跑着的服务调用新 gem 时报未初始化常量，例如：

```
NameError: uninitialized constant Api::V1::WebauthnController::WebAuthn
```

原因：Rails 只在**进程启动时**执行一次 `Bundler.require`。开发环境的热重载只重新加载 `app/` 下的类，不会重新加载 gem 常量；如果 api 容器在 gem 装进 bundle 之前就已经启动，旧进程里始终没有这个常量。

处理：

```bash
docker compose exec api bundle install
docker compose restart api sidekiq   # 让新 gem 进入进程
```

判断方法：`bundle exec ruby -e "require '我们要用的 gem'"` 或 `bundle list | grep 名称` 能正常输出，说明 gem 已安装，问题只在旧进程，重启即可，不用改代码。
