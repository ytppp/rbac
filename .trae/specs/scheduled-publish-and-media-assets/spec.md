# 规格：内容定时发布 + 图片资产管理

## 目标
1. 审核通过后可选择「立即发布」或「定时发布」，运营可排期；到点自动上线并通知作者，任务异常不会提前上线。
2. 图片从「扫目录」升级为「资产表」：记录上传人、尺寸、大小、引用数；被引用禁止删除；支持搜索、未引用筛选、批量删除、存储统计。

## 一、内容定时发布

### 数据与模型
- 新迁移 `api/db/migrate/20261127000006_add_scheduled_at_to_notes.rb`
  - `add_column :notes, :scheduled_at, :datetime`
  - `add_index :notes, :scheduled_at`
- `api/app/models/note.rb`
  - `STATUSES = { draft: 0, pending: 1, published: 2, archived: 3, rejected: 4, scheduled: 5 }`
  - 校验：`status == "scheduled"` 时 `scheduled_at` 必填且必须 `> Time.current`（自定义校验方法）。
- `api/app/serializers/note_serializer.rb`
  - `render_admin` 增加 `scheduled_at: note.scheduled_at&.iso8601`。
- `api/app/models/note_review.rb`
  - `ACTIONS` 增加 `schedule_publish`、`unschedule`。
  - `schedule_publish` 允许 reviewer 为空（系统任务）。
- `api/app/models/admin_audit_log.rb`
  - `ACTIONS` 增加 `schedule_publish`、`unschedule`。
  - `ACTION_TEXT` 增加 `"schedule_publish" => "定时发布"`、`"unschedule" => "取消排期"`。

### 审核通过接口
`api/app/controllers/api/v1/admin/reviews_controller.rb#approve`
- 读取 `params[:scheduled_at]`：
  - 为空 → 保持现有逻辑，`pending → published`。
  - 非空 → `Time.zone.parse`，解析失败或 `<= Time.current` → `render_error(:unprocessable_content, "定时发布时间必须晚于当前时间")`，返回 422，不改变状态。
  - 合法未来时间 → `status = "scheduled"`、`scheduled_at = 解析值`，写 `NoteReview`（action `approve`，`to_status` 为 scheduled，reason「审核通过，定时于 … 发布」），写审计（before/after 含 status、scheduled_at），`NotePublishJob.set(wait_until: scheduled_at).perform_later(note.id)`。
- 立即发布分支行为不变。
- 两个分支都在状态保存后发送 `NotificationJob.perform_later(user_id:, action: "review", note_id:)`。

### 定时发布任务
新增 `api/app/jobs/note_publish_job.rb`
```ruby
class NotePublishJob < ApplicationJob
  queue_as :default

  def perform(note_id)
    note = Note.find_by(id: note_id)
    return if note.nil? || !note.scheduled?
    if note.scheduled_at.present? && note.scheduled_at > Time.current
      self.class.set(wait_until: note.scheduled_at).perform_later(note.id)
      return
    end

    Note.transaction do
      note.update!(status: "published", scheduled_at: nil)
      NoteReview.create!(
        note: note,
        from_status: Note::STATUSES[:scheduled],
        to_status: Note::STATUSES[:published],
        action: "schedule_publish",
        reviewer: nil,
        reason: "定时发布任务自动上线"
      )
      AdminAuditLog.create!(
        user: nil,
        action: "schedule_publish",
        target_type: "Note",
        target_id: note.id,
        target_label: note.title,
        changeset: { "before" => { "status" => "scheduled", "scheduled_at" => note.scheduled_at&.iso8601 },
                     "after" => { "status" => "published", "scheduled_at" => nil } }
      )
    end
    NotificationJob.perform_later(user_id: note.user_id, action: "review", note_id: note.id)
  end
end
```
- 注意：`AdminAuditLog` 的 before 必须在 `update!` 前取快照，实现时按此调整。

### 内容编辑接口
`api/app/controllers/api/v1/admin/notes_controller.rb#update`
- 新增参数 `params[:scheduled_at]`（不放进 `note_params`，单独处理）。
- 显式改状态为 `scheduled`：要求 `scheduled_at` 合法且未来，否则 422；写入 `updates[:scheduled_at]`。
- 从 `scheduled` 离开（改为 published/pending/draft/rejected/archived）：`updates[:scheduled_at] = nil`。
- 状态仍为 `scheduled` 但传了新的 `scheduled_at`：视为改排期，更新并重新入队。
- 已排期内容被修改正文/标签且未显式改状态：自动回到 `pending`、清空 `scheduled_at`，审核动作 `auto_pending`，原 job 因状态非 scheduled 自动空跑。
- `action_for_manual_change` 增加映射：
  - `pending → scheduled` → `approve`
  - `scheduled → published` → `schedule_publish`
  - `scheduled → pending/draft` → `unschedule`
- `note_audit_snapshot` 增加 `"scheduled_at" => note.scheduled_at&.iso8601`。
- 事务提交后：状态为 `scheduled` 则 `NotePublishJob.set(wait_until: note.scheduled_at).perform_later(note.id)`。

### 后台前端
- `admin/src/types/index.ts`
  - `NoteStatus` 增加 `'scheduled'`。
  - `AdminNote` 增加 `scheduled_at?: string | null`；`NotePayload` 增加 `scheduled_at?: string | null`。
  - `ReviewRecord['action']` 联合类型增加 `'schedule_publish' | 'unschedule'`。
- `admin/src/api/review.ts`
  - `approveReview(id: number, scheduledAt?: string)`，有值时 POST body `{ scheduled_at: scheduledAt }`。
- `admin/src/views/content/review/index.vue`
  - 「通过」不再直接确认，改为弹窗：radio「立即发布 / 定时发布」+ `el-date-picker type="datetime"`（`disabled-date` 禁用过去日期，提交前校验时间必须晚于当前）。
  - 调用 `approveReview(row.id, scheduledAt)`；成功后提示「已通过并排期」或「已通过并发布」。
  - `statusOptions`、`STATUS_MAP`、`ACTION_LABELS` 增加 scheduled / schedule_publish / unschedule。
- `admin/src/views/content/note/index.vue`
  - `statusOptions`、`STATUS_MAP` 增加「已排期」。
  - 状态列：`scheduled` 时展示 `scheduled_at` 时间。
  - 编辑弹窗：状态选 `scheduled` 时显示必填 datetime picker，`buildPayload` 带 `scheduled_at`；其他状态不传。
  - `REVIEW_ACTION_LABELS`、`reviewItemType`、`reviewItemTagType` 增加两个新动作。

## 二、图片资产管理

### 数据与模型
- 新迁移 `api/db/migrate/20261127000007_create_media_assets.rb`
  - 表 `media_assets`：`url`(string, null:false, unique index)、`storage_key`(string, null:false)、`filename`(string)、`content_type`(string)、`byte_size`(bigint, default 0)、`width`(integer)、`height`(integer)、`scope`(string, default "notes")、`uploader_id`(bigint, index)、timestamps。
  - 回填现有 `public/uploads/notes` 文件：url 用 `UploadStorage.public_base` 规则拼接，filename/storage_key/byte_size/content_type 写入，width/height 留空；已存在 url 跳过。
- 新增 `api/app/models/media_asset.rb`
  - `belongs_to :uploader, class_name: "User", optional: true`
  - 校验 `url`、`storage_key` 存在且 `url` 唯一。
  - `reference_count`：统计 `Note` 中 `cover_url = url` 或 `content LIKE %url%` 或 `sections::text LIKE %url%` 的条数。
  - `scope :unused`：SQL `NOT EXISTS` 子查询，条件同上，供列表筛选。
- 新增 `api/app/services/image_dimensions.rb`
  - 纯 Ruby 解析 PNG / JPEG / WebP 宽高，输入文件路径，失败返回 `nil`；不引入新 gem。

### 素材接口
`api/app/controllers/api/v1/admin/note_images_controller.rb`
- `create`：落盘成功后登记 `MediaAsset`（url、storage_key=`notes/<文件名>`、原始 filename、content_type、byte_size、width/height、uploader=current_user）；返回 `{ url }` 不变。
- `index`：改为查 `MediaAsset`，按 `created_at desc`；`keyword` 模糊匹配 filename/url；`usage=unused` 只返回 `unused`。
  - `items`：`{ id, name, url, size, width, height, references, uploader, created_at }`。
  - `stats`：`{ total_count, total_size, unused_count, unused_size }`。
  - `meta`：沿用分页结构。
- `destroy`：按 `params[:id]` 或 `params[:url]` 定位资产；`reference_count > 0` → 422「图片正在被 N 条内容引用，无法删除」；否则删文件 + 删记录。
- 新增 `batch`：`params[:ids]`，逐条处理，被引用跳过并计入 `skipped/errors`，返回 `{ processed, skipped, errors }`。
- 路由：`api/config/routes.rb` 增加 `delete "note_images/batch", to: "note_images#batch"`。

### 后台前端
- `admin/src/api/media.ts`
  - `MediaItem` 增加 id/width/height/references/uploader；新增 `MediaStats`、`MediaListResult.stats`、`MediaQuery.usage`。
  - `fetchMedia` 支持 usage；`deleteMedia(id)`；新增 `batchDeleteMedia(ids)`。
- `admin/src/views/content/media/index.vue` 重写：
  - 顶部存储统计（总数 / 总大小 / 未引用数量与大小）。
  - 工具栏：关键词、使用状态筛选（全部 / 未引用）、上传。
  - 卡片：缩略图、文件名、尺寸、大小、上传人、引用数角标、复制链接、删除（被引用禁用并提示）、多选。
  - 批量删除按钮，显示选中数量，提示跳过被引用项。
  - 上传后自动刷新统计与列表。

## 三、验证
1. `docker compose exec -T api bundle exec rails db:migrate`。
2. 新增 RSpec：
   - `api/spec/requests/api/v1/scheduled_publish_spec.rb`
     - approve 带未来时间 → scheduled 且 `scheduled_at` 正确、已入队。
     - approve 不带时间 → published。
     - approve 过去时间/非法格式 → 422 且状态不变。
     - `NotePublishJob.perform_now`（用 `update_columns` 把 `scheduled_at` 改成过去）→ published、`scheduled_at` 为空、流水 action `schedule_publish`。
     - 公开 `GET /api/v1/notes` 不含 scheduled。
     - `PATCH /admin/notes/:id` 取消排期 → scheduled_at 清空、状态回到 pending/draft。
   - `api/spec/requests/api/v1/media_assets_spec.rb`
     - 上传后登记资产（可 mock 文件）。
     - 被引用删除 → 422；未引用删除 → 200 且记录消失。
     - `usage=unused` 只返回未被引用项。
     - 批量删除跳过被引用项。
3. `docker compose exec -T api bundle exec rspec` 全绿。
4. `docker compose exec -T admin npm run build` 通过（含 vue-tsc）。
5. `curl http://localhost:3001/` 返回 200。

## 约束
- 不改 app 端展示逻辑：公开接口只查 `published`，排期内容不会提前出现。
- 保持 `db/seeds.rb` 幂等；素材库沿用 `content:media:list/delete` 权限，不新增权限节点。
- 所有新状态写入必须同时登记 `NoteReview::ACTIONS` 与 `AdminAuditLog::ACTIONS`，避免 422。
