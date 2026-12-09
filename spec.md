# 后台增强三件套 · 需求规格（Spec）

> 范围：已获用户确认的三项功能，按顺序交付。
> 技术栈：Rails 7.1 JSON API（`api/`）+ Vue 3 / TS / Element Plus 管理端（`admin/`）+ Nuxt 客户端（`app/`）。
> 约束：管理端路由由后端菜单树动态生成；Element Plus 为按需加载，新增组件需在 `admin/src/components.d.ts` 补一行类型；中文注释与文案。

---

## 功能一：后台操作审计日志

### 目标
记录「谁 / 何时 / 对什么对象 / 做了什么变更（before → after）/ 来源 IP」，并提供只读查询页。

### 数据模型
新增迁移 `api/db/migrate/20261126000001_create_admin_audit_logs.rb`：

| 列 | 类型 | 说明 |
| --- | --- | --- |
| user_id | bigint，可空，FK → users（on_delete: nullify） | 操作人；账号被删后置空 |
| action | string, null: false | 动作码，见下 |
| target_type | string, null: false | 对象类型：User / Role / Permission / Note / Tag / Report |
| target_id | bigint，可空 | 对象主键；对象已删时保留 |
| target_label | string | 人话标识（用户邮箱 / 内容标题 / 角色名…） |
| changeset | jsonb, default: {} | `{ "before": {...}, "after": {...} }`，只记录业务字段，**绝不记录密码** |
| ip | string | `request.remote_ip` |
| created_at / updated_at | datetime | 时间轴 |

索引：`user_id`、`[target_type, target_id]`、`created_at`。

### 模型 `api/app/models/admin_audit_log.rb`
- `belongs_to :user, optional: true`
- 常量：
  - `ACTIONS = %w[create update delete status reset_password submit withdraw approve reject archive restore force_publish auto_pending handle_report]`
  - `TARGET_TYPES = %w[User Role Permission Note Tag Report]`
  - `ACTION_TEXT` / `TARGET_TYPE_TEXT` 中文映射。
- 校验 `action`、`target_type` 必填且在常量内；`target_id` 整数或空。
- scope `recent`（created_at desc, id desc）、`search(keyword)`（target_label / 操作人 name / email ILIKE，`left_joins(:user)`）。
- 实例方法 `action_text`、`target_type_text`。

### 公共写入方法
在 `api/app/controllers/api/v1/base_controller.rb` 增加私有方法：

```ruby
def write_audit_log(action:, target_type:, target_id:, target_label:, before: nil, after: nil)
  AdminAuditLog.create!(
    user: current_user,
    action: action.to_s,
    target_type: target_type.to_s,
    target_id: target_id,
    target_label: target_label.to_s,
    changeset: { "before" => before, "after" => after }.compact,
    ip: request.remote_ip
  )
end
```

### 埋点清单（动作 → before/after）
| 控制器 | 动作 | action | before / after |
| --- | --- | --- | --- |
| `users_controller` create | 新增用户 | create | after: email/name/status/role_ids |
| `users_controller` update | 编辑用户 | update | before/after: email/name/status/role_ids |
| `users_controller` destroy | 删除用户 | delete | before: email/name/status |
| `users_controller` status | 启停 | status | before/after: status |
| `users_controller` reset_password | 重置密码 | reset_password | 无（禁止记录密码） |
| `roles_controller` create/update/destroy | 角色增改删 | create/update/delete | name/code/description/status/permission_ids（destroy 仅 before） |
| `permissions_controller` create/update/destroy | 权限增改删 | create/update/delete | name/code/type/parent_id/path/component/icon/sort/status |
| `admin/notes_controller` create | 新建内容 | create | after: title/channel/status |
| `admin/notes_controller` update | 编辑内容 | 状态变更时用 `action_for_manual_change` 或 `auto_pending`；否则 update | before/after: title/channel/sort/status |
| `admin/notes_controller` destroy | 删除内容 | delete | before: title/status |
| `admin/notes_controller` submit / withdraw | 提交 / 撤回 | submit / withdraw | before/after: status |
| `admin/tags_controller` create/update/destroy | 标签增改删 | create/update/delete | name/sort |
| `admin/reports_controller` update | 处理举报 | handle_report | before/after: status + disposition |

### 查询接口
`GET /api/v1/admin/audit_logs`（权限 `system:audit:list`）
- Query：`page`、`per_page`、`keyword`、`action_type`、`target_type`、`start_at`、`end_at`（ISO 时间，可空）。
- 注意：**不能用 `action` 作为参数名**（Rails 保留），统一叫 `action_type`。
- 响应：
```json
{
  "items": [{
    "id": 1, "action": "update", "action_text": "修改",
    "target_type": "User", "target_type_text": "用户",
    "target_id": 3, "target_label": "a@b.com",
    "changeset": { "before": {...}, "after": {...} },
    "ip": "172.18.0.1", "created_at": "2026-11-26T10:00:00+08:00",
    "operator": { "id": 1, "name": "超级管理员", "email": "admin@example.com" }
  }],
  "filters": {
    "actions": [{ "value": "update", "text": "修改" }],
    "target_types": [{ "value": "User", "text": "用户" }]
  },
  "meta": { "page": 1, "per_page": 10, "total": 1, "total_pages": 1 }
}
```
- `operator` 在用户被删后为 `null`，前端显示「已删除用户」。

### 路由与菜单
- `api/config/routes.rb` 的 `namespace :admin` 内追加：`resources :audit_logs, only: %i[index]`。
- `api/db/seeds.rb` 在「系统管理」下追加菜单节点（sort 4）：
  - name: 操作日志，code: `system:audit`，type: menu，path: `/system/audit`，component: `system/audit/index`，icon: `Tickets`；
  - 子按钮：name 查询日志，code `system:audit:list`。
  - 超管自动全量授权；其他角色不分配。

### 管理端页面
- 新增 `admin/src/api/audit.ts`：`fetchAuditLogs(query)` → `request.get('/admin/audit_logs', { params })`，导出 `AuditLogEntry` / `AuditLogQuery` / `AuditLogResult` 类型。
- 新增 `admin/src/views/system/audit/index.vue`：
  - 工具栏：关键字搜索、操作类型下拉、对象类型下拉（选项来自接口 `filters`）、日期范围（`el-date-picker` type=daterange，value-format=YYYY-MM-DD）、查询、重置。
  - 表格列：时间、操作人（姓名 + 邮箱）、操作（tag）、对象（类型 + 标签）、变更摘要（逐字段「旧 → 新」，最多展示 2 个字段）、IP、详情按钮。
  - 详情弹窗：`el-descriptions` 展示元信息 + 逐字段 before → after；无变更时显示「无字段变更记录」。
  - 日期范围转 `start_at=YYYY-MM-DDT00:00:00`、`end_at=YYYY-MM-DDT23:59:59`（后端按 Beijing 时区解析）。
- `admin/src/components.d.ts` 增加 `ElDatePicker: typeof import('element-plus/es')['ElDatePicker']` 一行。

---

## 功能二：举报处理闭环

### 目标
处理举报时可选明确处置动作，处理结果通知举报人；详情可查看被举报内容全文。

### 处置动作
`PATCH /api/v1/admin/reports/:id`（权限 `content:report:handle`）

请求体：
```json
{ "disposition": "archive_note | delete_comment | warn_author | ban_user | reject", "remark": "可选备注" }
```

| disposition | 行为 | 举报状态 | 通知 |
| --- | --- | --- | --- |
| archive_note | `note.update!(status: :archived)` | resolved | 作者收 `review`；举报人收 `report` |
| delete_comment | `comment.destroy!` | resolved | 举报人收 `report` |
| warn_author | 仅记录 | resolved | 作者收 `warn`；举报人收 `report` |
| ban_user | 目标用户 `status: :disabled`（超管账号禁止封禁，需 403） | resolved | 举报人收 `report` |
| reject | 不做处置 | ignored | 举报人收 `report` |

- 统一写 `handled_by: current_user.id`、`handled_at: Time.current`。
- 找不到目标（评论已删等）时回退为仅记录并返回 422/可读错误。
- 所有处置都通过 `NotificationJob.perform_later` 通知举报人（action `report`，带 `note_id`）。

### 通知类型扩展
- `api/app/models/notification.rb`：`ACTIONS` 增加 `"report"`、`"warn"`。
- `app/i18n/locales/zh-CN.json` 与 `en-US.json` 的 `notification` 增加：
  - `"report": "你对「{title}」的举报已处理"`
  - `"warn": "内容「{title}」被举报，请注意内容规范"`
- `app/app/pages/notifications.vue`：`NoticeItem.action` 联合类型加 `'report' | 'warn'`；`openItem` 仅对 `comment/like/review` 跳转内容详情，`report/warn` 只标记已读（避免跳到已下架内容）。

### 举报详情返回全文
`admin/reports_controller#report_json` 扩展：
- `note`: `{ id, title, status, channel, author_name, cover_url, content, sections, user_id, created_at }`
- `comment`: `{ id, content, author: { id, name }, note_id, note_title }`
- 顶层追加 `handled_by` 操作人 `{ id, name }` 与 `handled_at`。

### 管理端页面重做
`admin/src/views/content/report/index.vue`：
- 表格保留状态筛选；新增「查看详情」按钮 → 弹窗展示被举报内容全文：
  - 内容：封面图、标题、频道、作者、状态、正文、sections（`<pre>` 格式化 JSON）。
  - 评论：评论正文、评论作者、所属内容标题。
- 「处理」按钮 → 弹窗：处置方式单选（根据举报对象过滤：评论举报显示「删除评论 / 警告作者 / 封禁用户 / 驳回」；内容举报显示「下架内容 / 警告作者 / 封禁用户 / 驳回」）+ 可选备注；提交后刷新。
- `admin/src/api/report.ts` 更新 `handleReport` 参数为 `{ disposition, remark? }`，并补全 `AdminReport` 字段。

---

## 功能三：审核批量操作 + 超时提醒 + 工作量统计

### 后端
`api/app/controllers/api/v1/admin/reviews_controller.rb`：
- 常量 `SLA_HOURS = ENV.fetch("REVIEW_SLA_HOURS", 24).to_i`。
- `index`：
  - 每条 item 增加 `waiting_hours`（当前时间与 `pending_since` 差，小时，保留 1 位）与 `overdue`（pending 且等待 ≥ SLA_HOURS）。
  - 新增 `overdue=true` 参数：`scope = scope.where(status: "pending").where(id: 子查询)`，子查询为 `NoteReview.group(:note_id).having("MAX(created_at) <= ?", SLA_HOURS.hours.ago).select(:note_id)`。
  - 响应新增 `summary: { pending: Note.pending.count, overdue: overdue_count }`（全局，不受筛选影响）。
- 新增 `POST /admin/reviews/batch`：
  - 权限：`approve` 用 `content:review:approve`，`reject` 用 `content:review:reject`。
  - 请求：`{ ids: number[], action: "approve" | "reject", reason?: string }`；驳回必须带 reason。
  - 仅处理 `pending` 的 note，逐条复用现有 `write_review` 与通知；返回 `{ processed, skipped, errors }`。
- 新增 `GET /admin/reviews/stats`（权限 `content:review:list`）：
```json
{
  "mine": { "today": 3, "total": 20, "approved": 15, "rejected": 5 },
  "team": [{ "id": 2, "name": "审核员A", "processed": 12 }]
}
```
- 路由：`resources :reviews, only: %i[index]` 的 `collection { post :batch; get :stats }`。

### 管理端
`admin/src/views/content/review/index.vue`：
- 顶部摘要条：待审总数、超时数。
- 工具栏新增「仅看超时」开关（`el-checkbox`）与「批量通过 / 批量驳回」按钮（按权限显隐）。
- 表格：新增多选列（`type="selection"`，仅 pending 可选）；新增「等待时长」列；超时行加行样式类高亮；超时标签。
- 批量驳回使用 `ElMessageBox.prompt` 收集原因；批量通过二次确认；完成后刷新列表与摘要。
- 新增「审核统计」按钮 → 弹窗展示我的今日 / 累计 / 通过 / 驳回，以及团队处理量列表。
- `admin/src/api/review.ts`：补 `waiting_hours`、`overdue`、`summary`、`batchReview`、`fetchReviewStats` 类型与方法。

---

## 非目标 / 明确不做
- 不做审计日志的导出 / 归档 / 保留期清理。
- 不做举报撤回、举报人匿名化。
- 不做审核员排班、自动分派、SLA 超时自动升级通知。
- 不引入新的权限管理页面改动（菜单仍由 seeds 维护）。

## 验证
1. `docker compose exec api bin/rails db:migrate`（新增迁移）。
2. `docker compose exec api bin/rails db:seed`（新菜单 / 权限）。
3. `docker compose exec api bundle exec rspec`（全绿；新增审计日志请求 spec）。
4. `cd admin && npm run build`（vue-tsc + vite 通过）。
5. 手工验收：
   - 超管登录 → 系统管理 → 操作日志，能按动作 / 对象 / 日期筛选，能看到刚才的用户编辑记录。
   - 举报管理 → 查看详情能看到全文；选择「警告作者」后，作者与举报人各自收到站内通知。
   - 审核队列 → 勾选多条批量通过；超时项有标识；仅看超时可过滤；审核统计有数据。

---

# 阶段 2：稳定性与账号安全（已实施）

## 令牌设计

- 三类 token：`access`（默认 2 小时，`JWT_ACCESS_EXPIRE_HOURS`）、`refresh`（默认 7 天，`JWT_REFRESH_EXPIRE_DAYS`）、`otp` 登录挑战票据（默认 5 分钟，`OTP_TOKEN_MINUTES`）。
- payload 字段：`user_id`、`type`、`jti`、`iat`、`exp`、`ver`、`sid`。
- `ver` 对应 `users.token_version`：改密、管理员重置密码、封禁时自增，已签发 token 立即作废。
- `sid` 对应 `user_sessions.sid`：每次登录建一条会话，请求时校验会话存在且未撤销；下线设备即吊销该会话。
- 升级说明：没有 `sid` 的历史 token 一律拒绝，发布后需重新登录一次。

## 数据模型

| 表 | 关键字段 | 说明 |
| --- | --- | --- |
| `user_sessions` | `sid`（唯一）、`ip`、`user_agent`、`last_seen_at`、`revoked_at` | 登录设备；活跃时间按分钟节流写入 |
| `security_events` | `action`、`detail`、`ip` | 安全活动流水，保留 90 天 |
| `webauthn_credentials` | `external_id`、`public_key`、`sign_count`、`nickname`、`last_used_at` | Passkey，单账号最多 5 个 |
| `login_logs` | `sid` | 登录日志关联设备会话，后台可据此一键下线该设备 |

`security_events.action` 取值：`login`、`password_change`、`password_reset`、`email_change`、`passkey_add`、`passkey_remove`、`otp_enable`、`otp_disable`、`otp_recovery`。

## 接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| POST | `/auth/passkey/options` | Passkey 登录挑战 |
| POST | `/auth/passkey/verify` | Passkey 登录校验，通过后直接发 token |
| GET / POST | `/profile/passkeys` | Passkey 列表 / 注册结果提交 |
| POST | `/profile/passkeys/options` | Passkey 注册挑战 |
| DELETE | `/profile/passkeys/:id` | 解绑 Passkey |
| POST | `/profile/otp/setup` | 生成密钥与二维码 |
| POST | `/profile/otp/confirm` | 校验动态码并启用，返回恢复码 |
| DELETE | `/profile/otp` | 关闭两步验证 |
| POST | `/profile/otp/recovery_codes` | 重新生成恢复码 |
| GET | `/profile/sessions` | 登录设备列表（标记当前设备） |
| DELETE | `/profile/sessions/:id` | 下线指定设备 |
| DELETE | `/profile/sessions` | 下线除当前设备外的全部设备 |
| GET | `/profile/security_events` | 最近 20 条安全活动（倒序，仅本人） |
| PATCH | `/users/:id/otp/reset` | 管理员重置他人两步验证（通知本人 + 审计日志 + 安全活动） |
| DELETE | `/login_logs/:id/session` | 按登录日志下线对应设备（需 `system:login_log:list`） |

## 策略与开关

- 高权限账号（超管或持有 `system:*` 权限）未开启两步验证时，业务接口返回 403，只放行 `me/logout`、个人资料与密码、OTP 绑定、菜单等白名单接口。
- 已绑定 Passkey 的高权限账号视为满足强认证，不再强制绑定 TOTP（`otp_setup_required=false`）。
- `OTP_ENABLED` 默认取 `Rails.env.production?`：开发 / 测试不强制，生产默认开启。
- 通知类开关：`LOGIN_ALERT_ENABLED`（异常登录）、`SECURITY_NOTICE_ENABLED`（敏感操作），关闭后只停发邮件，站内记录与审计日志不受影响。
- Passkey 依赖 `WEBAUTHN_ORIGINS`、`WEBAUTHN_RP_ID`、`WEBAUTHN_RP_NAME`。

## 定时任务

| 命令 | 说明 |
| --- | --- |
| `rake sessions:cleanup` | 删除 30 天前撤销的会话，以及超过 refresh 有效期无请求的会话 |
| `rake security_events:cleanup` | 删除 90 天前的安全活动流水 |

## 管理端

- 登录页：密码通过后进入两步验证步骤；支持「使用 Passkey 登录」。
- 个人中心：两步验证、Passkey 管理、登录设备（含当前设备标记与下线）、最近安全活动时间线。
- 社区端：`/security` 账号安全页，展示登录设备（可单台下线 / 下线其他设备）与最近安全活动，顶栏用户菜单提供入口。
- 登录日志：展示会话短标识；会话仍有效时可一键「下线设备」，操作写入审计日志（`revoke_session`）。

## 验证

1. `docker compose exec api bundle exec rspec`（328 examples, 0 failures）。
2. `docker compose exec admin npm run lint` + `npm run build`。
3. 开发环境实测：登录不再要求动态码；生产（或 `OTP_ENABLED=true`）高权限账号强制绑定。
4. `cd e2e && npx playwright test`：`security.spec.ts` 覆盖账号安全页入口、当前设备与登录活动、下线其他设备后 token 立即失效、两步验证绑定 / 关闭留痕。
