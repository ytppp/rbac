# 账号安全活动流水：个人中心「最近安全活动」的数据来源。
# 只记录动作与来源，不保存密码、验证码等敏感内容。
class SecurityEvent < ApplicationRecord
  belongs_to :user

  ACTIONS = {
    "login" => "登录",
    "password_change" => "修改密码",
    "password_reset" => "重置密码",
    "email_change" => "修改邮箱",
    "passkey_add" => "绑定 Passkey",
    "passkey_remove" => "解绑 Passkey",
    "otp_enable" => "开启两步验证",
    "otp_disable" => "关闭两步验证",
    "otp_recovery" => "重新生成恢复码"
  }.freeze

  validates :action, inclusion: { in: ACTIONS.keys }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # 记录一条活动。安全流水只用于展示，写失败不能影响主流程
  def self.record!(user:, action:, detail: nil, ip: nil)
    create!(user: user, action: action.to_s, detail: detail, ip: ip)
  rescue StandardError => e
    Rails.logger.warn("[security_event] 记录失败：#{e.class}: #{e.message}")
    nil
  end

  # 前端直接展示中文类型，避免前后端各维护一份文案
  def label
    ACTIONS.fetch(action, action)
  end
end
