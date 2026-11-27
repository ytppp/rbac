# 实施任务清单（Tasks）

> 依 spec.md 顺序执行；每完成一项即更新状态，并在对应阶段跑验证。

## 阶段 A：审计日志（功能一）

- [x] A1 新增迁移 `api/db/migrate/20261126000001_create_admin_audit_logs.rb`
  - 验收：`docker compose exec api bin/rails db:migrate` 成功；`db/schema.rb` 版本推进。
- [x] A2 新增模型 `api/app/models/admin_audit_log.rb`（常量 / 校验 / scope / 文案方法）
  - 验收：控制台可 `AdminAuditLog.create!` 并正确返回 `action_text`。
- [x] A3 `base_controller.rb` 增加 `write_audit_log`
  - 验收：私有方法可被各控制器调用，changeset 为空时不落 `before/after`。
- [x] A4 用户 / 角色 / 权限控制器埋点
  - 文件：`users_controller.rb`、`roles_controller.rb`、`permissions_controller.rb`
  - 验收：新增/编辑/删除/启停/重置密码后各产生一条日志；重置密码日志不含密码字段。
- [x] A5 内容 / 标签 / 举报控制器埋点
  - 文件：`admin/notes_controller.rb`、`admin/tags_controller.rb`、`admin/reports_controller.rb`
  - 验收：审核状态流转记录对应 action；内容删除后日志仍保留标题。
- [x] A6 审计查询接口 `admin/audit_logs_controller.rb` + 路由
  - 验收：`GET /api/v1/admin/audit_logs` 支持 `keyword/action_type/target_type/start_at/end_at`，无权限返回 403。
- [x] A7 菜单与权限 seeds
  - 验收：超管登录后侧边栏出现「系统管理 → 操作日志」，普通角色不可见。
- [x] A8 管理端 `api/audit.ts` + `views/system/audit/index.vue` + `components.d.ts` 补 `ElDatePicker`
  - 验收：筛选、分页、详情弹窗可用；`npm run build` 通过。
- [x] A9 审计日志请求 spec
  - 验收：`bundle exec rspec` 全绿。

## 阶段 B：举报处理闭环（功能二）

- [x] B1 `Notification::ACTIONS` 增加 `report` / `warn`；zh-CN、en-US 文案补齐
  - 验收：`Notification` 可创建这两类通知。
- [x] B2 重写 `admin/reports_controller.rb#update`：disposition 五选一、状态映射、通知举报人 / 作者、封禁保护
  - 验收：每种处置的状态与通知符合 spec 表格；封禁超管返回 403。
- [x] B3 扩展 `report_json`：内容全文 / 评论作者 / 处置人
  - 验收：详情接口返回完整字段，前端可直接渲染。
- [x] B4 `app/app/pages/notifications.vue` 适配新 action 与跳转规则
  - 验收：`report/warn` 通知只标已读不跳转；其余保持原行为。
- [x] B5 管理端 `views/content/report/index.vue` 重做 + `api/report.ts` 更新
  - 验收：详情弹窗展示全文；处理弹窗按对象类型给出正确处置项；提交成功后刷新。
- [x] B6 举报处理请求 spec（可选但建议）
  - 验收：覆盖下架/警告/封禁/驳回四条路径。

## 阶段 C：审核批量 + 超时 + 统计（功能三）

- [x] C1 `reviews_controller.rb`：SLA 计算、`overdue` 筛选、`summary`
  - 验收：超时项计算正确；`overdue=true` 只返回超时待审。
- [x] C2 `reviews_controller.rb`：`batch` 与 `stats` 动作 + 路由
  - 验收：批量通过/驳回返回 processed/skipped/errors；非 pending 被跳过；stats 数据正确。
- [x] C3 管理端 `views/content/review/index.vue`：摘要、超时高亮/筛选、多选批量、统计弹窗
  - 验收：批量操作后列表与摘要同步刷新；权限控制正确。
- [x] C4 `api/review.ts` 类型与方法补齐
  - 验收：`npm run build` 通过。
- [x] C5 回归验证：`bundle exec rspec` + `npm run build`
  - 验收：后端 0 failure，前端构建成功。
