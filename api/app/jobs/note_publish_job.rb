# 定时发布任务：审核通过时按 scheduled_at 入队，到点后把内容正式上线。
# 设计原则：
#   - 非 scheduled 状态直接空跑，避免取消排期后仍被旧任务发布；
#   - 未到时间则重新排期，兼容提前执行 / 改排期；
#   - 发布、审核流水、审计日志在同一事务内完成。
class NotePublishJob < ApplicationJob
  queue_as :default

  def perform(note_id)
    note = Note.find_by(id: note_id)
    return if note.nil? || !note.scheduled?

    if note.scheduled_at.present? && note.scheduled_at > Time.current
      self.class.set(wait_until: note.scheduled_at).perform_later(note.id)
      return
    end

    scheduled_at = note.scheduled_at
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
        changeset: {
          "before" => { "status" => "scheduled", "scheduled_at" => scheduled_at&.iso8601 },
          "after" => { "status" => "published", "scheduled_at" => nil }
        }
      )
    end

    NotificationJob.perform_later(user_id: note.user_id, action: "review", note_id: note.id)
  end
end
