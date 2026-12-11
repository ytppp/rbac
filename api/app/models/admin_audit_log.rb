# 后台操作审计日志：记录「谁 / 何时 / 对什么对象 / 做了什么变更」，用于追溯与合规。
# 只读模型，业务侧通过 BaseController#write_audit_log 写入。
class AdminAuditLog < ApplicationRecord
  # 动作码：覆盖用户 / 角色 / 权限 / 内容 / 标签 / 举报等后台写操作
  ACTIONS = %w[
    create update delete status reset_password reset_passkeys revoke_session reset_otp
    submit withdraw save_draft approve reject archive restore force_publish auto_pending
    schedule_publish unschedule
    flag handle_report
    ban unban mute unmute
  ].freeze

  # 目标对象类型：存模型类名，避免中文硬编码进数据库
  TARGET_TYPES = %w[User Role Permission Note Tag Report Channel Announcement SensitiveWord UserSession].freeze

  ACTION_TEXT = {
    "create" => "新增",
    "update" => "修改",
    "delete" => "删除",
    "status" => "启停",
    "reset_password" => "重置密码",
    "reset_passkeys" => "重置两步验证",
    "reset_otp" => "重置两步验证",
    "revoke_session" => "下线登录设备",
    "submit" => "提交审核",
    "withdraw" => "撤回",
    "save_draft" => "存为草稿",
    "approve" => "审核通过",
    "flag" => "运营标记",
    "reject" => "审核驳回",
    "archive" => "下架",
    "restore" => "重新发布",
    "force_publish" => "强制发布",
    "auto_pending" => "自动打回待审",
    "handle_report" => "处理举报",
    "schedule_publish" => "定时发布",
    "unschedule" => "取消排期",
    "ban" => "封禁",
    "unban" => "解封",
    "mute" => "禁言",
    "unmute" => "解除禁言"
  }.freeze

  TARGET_TYPE_TEXT = {
    "User" => "用户",
    "Role" => "角色",
    "Permission" => "权限",
    "Note" => "内容",
    "Tag" => "标签",
    "Report" => "举报",
    "Channel" => "频道",
    "Announcement" => "公告",
    "SensitiveWord" => "敏感词",
    "UserSession" => "登录设备"
  }.freeze

  # 操作人可能已被删除
  belongs_to :user, optional: true

  validates :action, presence: true, inclusion: { in: ACTIONS }
  validates :target_type, presence: true, inclusion: { in: TARGET_TYPES }
  validates :target_id, numericality: { only_integer: true }, allow_nil: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # 按对象标识 / 操作人姓名 / 邮箱模糊搜索
  scope :search, ->(keyword) {
    next all if keyword.blank?

    pattern = "%#{sanitize_sql_like(keyword.to_s.strip)}%"
    left_joins(:user).where(
      "admin_audit_logs.target_label ILIKE :pattern OR users.name ILIKE :pattern OR users.email ILIKE :pattern",
      pattern: pattern
    )
  }

  def action_text
    ACTION_TEXT[action] || action
  end

  def target_type_text
    TARGET_TYPE_TEXT[target_type] || target_type
  end
end
