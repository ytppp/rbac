# 公告/站内信投递：
#   - 全员公告：给所有启用账号 fan-out 一条 system 通知
#   - 指定用户：只给该用户投递
# 使用 insert_all 批量写入，避免几百个用户逐条 create。
class AnnouncementDelivery
  class << self
    def call(announcement)
      now = Time.current
      user_ids = recipient_ids(announcement)
      rows = user_ids.map do |user_id|
        {
          user_id: user_id,
          action: "system",
          title: announcement.title,
          body: announcement.body,
          announcement_id: announcement.id,
          created_at: now,
          updated_at: now
        }
      end

      Notification.insert_all(rows) if rows.any?
      announcement.update!(recipients_count: rows.size)
    end

    private

    def recipient_ids(announcement)
      scope = User.where(status: :enabled)
      scope = scope.where(id: announcement.user_id) if announcement.target_user?
      scope.pluck(:id)
    end
  end
end
