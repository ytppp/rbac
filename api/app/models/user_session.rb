# 登录设备会话：一个用户可以有多个在线设备，每个会话对应一组 JWT
class UserSession < ApplicationRecord
  belongs_to :user

  scope :active, -> { where(revoked_at: nil) }
  scope :recent, -> { order(last_seen_at: :desc, created_at: :desc) }

  # 活跃时间按分钟节流，避免每个请求都写一次库
  TOUCH_INTERVAL = 1.minute

  def active?
    revoked_at.nil?
  end

  # 下线：保留记录便于排查，只标记时间；对应 token 立刻被认证层拒绝
  def revoke!
    update!(revoked_at: Time.current)
  end

  def touch_seen!
    return if last_seen_at.present? && last_seen_at > TOUCH_INTERVAL.ago

    update_column(:last_seen_at, Time.current)
  end
end
