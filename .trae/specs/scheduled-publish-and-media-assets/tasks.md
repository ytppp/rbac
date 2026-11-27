# 任务清单：定时发布 + 图片资产

## A. 定时发布（后端）
- [ ] A1 迁移 `20261127000006_add_scheduled_at_to_notes.rb`：notes.scheduled_at + 索引；执行 db:migrate。
- [ ] A2 `Note::STATUSES` 加 `scheduled: 5`；scheduled 必须带未来时间校验；`render_admin` 输出 `scheduled_at`。
- [ ] A3 `NoteReview::ACTIONS` 加 `schedule_publish`、`unschedule`；`AdminAuditLog::ACTIONS/ACTION_TEXT` 同步。
- [ ] A4 `reviews_controller#approve` 支持 `scheduled_at`：未来时间 → scheduled + 入队；过去/非法 → 422。
- [ ] A5 新增 `NotePublishJob`：到点事务内 published + 清空 scheduled_at + 写 review/audit，事务后通知作者；未到期自动重排，非 scheduled 直接返回。
- [ ] A6 `notes_controller#update`：支持 scheduled_at；进入/离开/改排期；已排期内容编辑自动回 pending；动作映射与审计快照。
- [ ] A7 增加 RSpec `scheduled_publish_spec.rb`（approve 两分支、422、job、公开接口、取消排期）。

## B. 定时发布（后台 UI）
- [ ] B1 `types/index.ts`：NoteStatus/AdminNote/NotePayload/ReviewRecord 增加排期字段与动作。
- [ ] B2 `api/review.ts#approveReview` 支持可选 scheduledAt。
- [ ] B3 审核页「通过」改弹窗（立即/定时 + datetime picker，过去时间禁用），标签表补 scheduled/schedule_publish/unschedule。
- [ ] B4 内容页状态筛选/标签/列表显示排期时间；编辑弹窗支持 scheduled + scheduled_at；动作文案补充。

## C. 图片资产（后端）
- [ ] C1 迁移 `20261127000007_create_media_assets.rb`：建表 + 回填现有文件；执行 db:migrate。
- [ ] C2 新增 `MediaAsset` 模型：校验、uploader、reference_count、unused scope。
- [ ] C3 新增 `ImageDimensions`：PNG/JPEG/WebP 宽高解析，失败 nil。
- [ ] C4 `note_images_controller`：create 登记资产；index 查表 + 搜索 + unused 过滤 + stats；destroy 引用保护；batch 批量删除。
- [ ] C5 路由增加 `delete note_images/batch`。
- [ ] C6 增加 RSpec `media_assets_spec.rb`（登记、引用保护、未引用删除、unused 过滤、批量跳过）。

## D. 图片资产（后台 UI）
- [ ] D1 `api/media.ts`：类型扩展、usage、deleteMedia(id)、batchDeleteMedia。
- [ ] D2 重写 `media/index.vue`：存储统计、筛选、卡片元信息/引用角标、多选批量删除、引用禁用删除。

## E. 验证与收尾
- [ ] E1 执行迁移，确认 schema 更新且 seed 可重复执行。
- [ ] E2 `docker compose exec -T api bundle exec rspec` 全绿。
- [ ] E3 `docker compose exec -T admin npm run build` 通过。
- [ ] E4 `curl http://localhost:3001/` 返回 200；人工核对审核弹窗与素材库交互。

## 验收标准
- 审核通过可选立即/定时；定时内容在到点前不出现在 app，公开接口不含 scheduled。
- 定时任务失败或重复执行不会提前上线；取消排期/改排期/编辑已排期内容行为正确且可追溯。
- 素材库可搜索、筛选未引用、查看尺寸/大小/引用数/上传人；被引用图片无法删除；批量删除跳过被引用项并反馈。
