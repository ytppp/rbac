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

  # 说明文案的稳定标识：detail 仍存中文供后台排查，前端按 detail_code 做多语言渲染
  DETAIL_CODES = {
    "password_login" => "密码登录",
    "otp_login" => "两步验证登录",
    "passkey_2fa_login" => "两步验证登录",
    "passkey_login" => "Passkey 登录",
    "register_login" => "注册并登录",
    "admin_reset" => "管理员重置"
  }.freeze

  # 安全流水只在个人中心展示最近活动，超过保留期即可清理
  RETENTION = 90.days

  validates :action, inclusion: { in: ACTIONS.keys }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # 删除过期流水，交给每日定时任务调用；返回删除条数
  def self.purge!(before: RETENTION.ago)
    where("created_at < ?", before).delete_all
  end

  # 记录一条活动。安全流水只用于展示，写失败不能影响主流程。
  # 传 detail_code 时自动补上中文 detail，避免调用方重复写两份文案。
  def self.record!(user:, action:, detail: nil, detail_code: nil, ip: nil)
    create!(
      user: user,
      action: action.to_s,
      detail: detail || DETAIL_CODES[detail_code],
      detail_code: detail_code,
      ip: ip
    )
  rescue StandardError => e
    Rails.logger.warn("[security_event] 记录失败：#{e.class}: #{e.message}")
    nil
  end

  # 前端直接展示中文类型，避免前后端各维护一份文案
  def label
    ACTIONS.fetch(action, action)
  end
end
