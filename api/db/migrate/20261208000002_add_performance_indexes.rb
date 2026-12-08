# 高频查询索引治理：
#   - 首页 feed 排序（status + 置顶 / 推荐 / 手动排序）
#   - 作者侧「我的内容」与作者主页（user_id + status + 排序）
#   - 评论区顶层 / 楼中楼排序
#   - 通知、收藏、点赞、举报、审计日志的时间倒序分页
#   - 内容搜索的 ILIKE 模糊匹配（pg_trgm GIN，扩展不可用时自动跳过）
class AddPerformanceIndexes < ActiveRecord::Migration[7.1]
  def up
    # 模糊搜索用 pg_trgm；托管数据库权限不足时跳过，避免整个迁移失败
    begin
      enable_extension "pg_trgm" unless extension_enabled?("pg_trgm")
    rescue ActiveRecord::StatementInvalid => e
      say "跳过 pg_trgm（无权限）：#{e.message}"
    end

    # 首页 feed：WHERE status = published ORDER BY pinned DESC, recommended DESC, sort ASC, id ASC
    add_index :notes, %i[status pinned recommended sort id],
              name: "index_notes_on_feed_order",
              order: { pinned: :desc, recommended: :desc }

    # 个人中心「我发布的」与作者主页：按用户 + 状态过滤后排序
    add_index :notes, %i[user_id status sort id], name: "index_notes_on_user_status_sort"

    # 频道启用状态 join + 发布状态过滤
    add_index :notes, %i[channel_id status], name: "index_notes_on_channel_status"

    # 评论：顶层按热度/时间排序
    add_index :comments, %i[note_id parent_id likes_count created_at],
              name: "index_comments_on_note_parent_likes"
    # 评论：楼中楼按时间正序
    add_index :comments, %i[parent_id created_at id], name: "index_comments_on_parent_created"

    # 我的点赞 / 我的收藏：按用户过滤后按收藏时间倒序
    add_index :note_likes, %i[user_id created_at], name: "index_note_likes_on_user_created"
    add_index :note_favorites, %i[user_id created_at], name: "index_note_favorites_on_user_created"

    # 通知列表：按用户过滤后按时间倒序
    add_index :notifications, %i[user_id created_at], name: "index_notifications_on_user_created"

    # 举报后台：按状态筛选 + 时间倒序
    add_index :reports, %i[status created_at], name: "index_reports_on_status_created"
    add_index :reports, :created_at, name: "index_reports_on_created_at"

    # 审计日志：按动作筛选 + 时间倒序
    add_index :admin_audit_logs, %i[action created_at], name: "index_admin_audit_logs_on_action_created"

    return unless extension_enabled?("pg_trgm")

    # 内容搜索：title / author_name / channel 的 ILIKE '%关键词%'
    add_index :notes, :title, using: :gin, opclass: :gin_trgm_ops, name: "index_notes_on_title_trgm"
    add_index :notes, :author_name, using: :gin, opclass: :gin_trgm_ops, name: "index_notes_on_author_name_trgm"
    add_index :notes, :channel, using: :gin, opclass: :gin_trgm_ops, name: "index_notes_on_channel_trgm"
  end

  def down
    remove_index :notes, name: "index_notes_on_title_trgm", if_exists: true
    remove_index :notes, name: "index_notes_on_author_name_trgm", if_exists: true
    remove_index :notes, name: "index_notes_on_channel_trgm", if_exists: true

    remove_index :notes, name: "index_notes_on_feed_order", if_exists: true
    remove_index :notes, name: "index_notes_on_user_status_sort", if_exists: true
    remove_index :notes, name: "index_notes_on_channel_status", if_exists: true
    remove_index :comments, name: "index_comments_on_note_parent_likes", if_exists: true
    remove_index :comments, name: "index_comments_on_parent_created", if_exists: true
    remove_index :note_likes, name: "index_note_likes_on_user_created", if_exists: true
    remove_index :note_favorites, name: "index_note_favorites_on_user_created", if_exists: true
    remove_index :notifications, name: "index_notifications_on_user_created", if_exists: true
    remove_index :reports, name: "index_reports_on_status_created", if_exists: true
    remove_index :reports, name: "index_reports_on_created_at", if_exists: true
    remove_index :admin_audit_logs, name: "index_admin_audit_logs_on_action_created", if_exists: true
  end
end
