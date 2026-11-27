# 封禁到期自动解禁：入队时按 banned_until 定时执行；提前执行会重新排期。
class UserBanExpiryJob < ApplicationJob
  queue_as :default

  def perform(user_id)
    user = User.find_by(id: user_id)
    return if user.nil? || !user.disabled? || user.banned_until.blank?

    if user.banned_until > Time.current
      self.class.set(wait_until: user.banned_until).perform_later(user.id)
      return
    end

    expiry = user.banned_until
    return unless user.lift_expired_ban!

    Notification.create!(
      user_id: user.id,
      action: "system",
      title: "账号封禁已解除",
      body: "你的账号封禁已于 #{expiry.strftime('%Y-%m-%d %H:%M')} 到期，现已恢复正常使用。"
    )
  end
end
