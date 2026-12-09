# 用户模型，对应 users 表。
class User < ApplicationRecord
  has_secure_password

  STATUSES = { disabled: 0, enabled: 1 }.freeze
  enum :status, STATUSES, validate: true

  # --- 关联 ---
  has_many :user_roles, dependent: :destroy

  has_many :roles, through: :user_roles

  # 登录设备会话：下线一台设备就是吊销一条记录
  has_many :user_sessions, dependent: :destroy

  # 安全活动流水：个人中心「最近安全活动」
  has_many :security_events, dependent: :destroy

  # Passkey 设备凭证：删除用户时一并清理
  has_many :webauthn_credentials, dependent: :destroy

  has_many :note_likes, dependent: :destroy
  # 评论、评论点赞、内容收藏
  has_many :comments, dependent: :destroy
  has_many :comment_likes, dependent: :destroy
  has_many :note_favorites, dependent: :destroy
  # 站内通知与举报
  has_many :notifications, dependent: :destroy
  has_many :reports, dependent: :destroy

  # 该用户创建的内容；删除用户时保留内容，只解除作者关联
  has_many :notes, dependent: :nullify

  # --- 校验规则 ---
  validates :email,
            presence: true,
            uniqueness: { case_sensitive: false },
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "格式不正确" }

  validates :name, presence: true, length: { maximum: 50 }

  # 密码策略：至少 8 位，且同时包含字母与数字
  PASSWORD_MIN_LENGTH = 8

  # 密码非直接存库，allow_nil 让「不提密码」的更新也能通过校验
  validates :password, length: { maximum: 72 }, allow_nil: true
  validate :password_must_be_strong, if: -> { password.present? }

  normalizes :email, with: ->(value) { value.to_s.strip.downcase }
  normalizes :name, with: ->(value) { value.to_s.strip }

  # 昵称是内容署名的展示来源：改名后同步到历史内容，避免文章仍显示旧昵称
  after_update :sync_notes_author_name, if: :saved_change_to_name?

  # 改密码 / 封禁时递增 token 版本号，让已签发的 JWT 立即失效
  before_update :revoke_issued_tokens, if: :revoke_tokens_on_update?

  # --- scope ---
  scope :search, ->(keyword) {
    next all if keyword.blank?

    # 转义 % 和 _，避免用户输入被当成 SQL 通配符
    pattern = "%#{sanitize_sql_like(keyword.to_s.strip)}%"
    where("users.email ILIKE :pattern OR users.name ILIKE :pattern", pattern: pattern)
  }

  # --- 业务方法 ---

  # 密码强度校验：返回错误文案，通过时返回 nil。
  # 注册 / 找回密码 / 后台重置共用同一套规则，避免前后端提示不一致。
  def self.password_strength_error(password)
    value = password.to_s
    return "密码至少 #{PASSWORD_MIN_LENGTH} 位" if value.length < PASSWORD_MIN_LENGTH
    return "密码需同时包含字母和数字" unless value.match?(/[A-Za-z]/) && value.match?(/\d/)

    nil
  end

  # --- 两步验证（TOTP）---

  OTP_ISSUER_FALLBACK = "行迹".freeze
  # 容忍客户端与服务端 ±30 秒的时钟偏差
  OTP_DRIFT_SECONDS = 30
  OTP_RECOVERY_CODE_COUNT = 10
  # 持有 system:* 权限的账号视为高权限账号，必须开启两步验证
  OTP_REQUIRED_PERMISSION_PREFIX = "system:".freeze

  # 两步验证总开关：默认只在生产环境启用，
  # 开发 / 测试避免每次登录都要输动态码；需要联调时用 OTP_ENABLED=true 打开。
  def self.otp_globally_enabled?
    ENV.fetch("OTP_ENABLED", Rails.env.production?.to_s) == "true"
  end

  # 已扫码但还没确认：只落了密钥，尚未启用
  def otp_configured?
    otp_secret.present?
  end

  def otp_enabled?
    otp_configured? && otp_enabled_at.present?
  end

  # 登录是否需要动态码：总开关打开且本人已启用才挑战
  def otp_login_required?
    self.class.otp_globally_enabled? && otp_enabled?
  end

  def otp_issuer
    ENV["OTP_ISSUER"].presence || OTP_ISSUER_FALLBACK
  end

  # 是否已绑定 Passkey：绑定过设备凭证的账号同样满足强认证要求
  def passkey_enabled?
    webauthn_credentials.exists?
  end

  # 高权限账号（超管或持有 system:* 权限）未开启两步验证时必须先绑定。
  # 已启用两步验证或已绑定 Passkey 的账号不再拦截；普通注册用户没有 system:* 权限，不受影响。
  # 开发环境默认关闭该策略，只有生产（或显式 OTP_ENABLED=true）才会强制。
  def otp_setup_required?
    return false unless self.class.otp_globally_enabled?
    return false if otp_enabled?
    # 先排除普通用户，避免每个请求都多查一次 Passkey
    return false unless high_privilege_account?
    # 绑定过 Passkey 等同于具备强认证能力，不必再强制 TOTP
    return false if passkey_enabled?

    true
  end

  # 超管或持有 system:* 权限的账号视为高权限
  def high_privilege_account?
    return true if super_admin?

    permission_codes.any? { |code| code.start_with?(OTP_REQUIRED_PERMISSION_PREFIX) }
  end

  # 生成新密钥并落库，同时作废旧密钥与恢复码；启用时间留空，等确认接口再写
  def reset_otp_secret!
    update_columns(
      otp_secret: ROTP::Base32.random,
      otp_enabled_at: nil,
      otp_last_used_at: nil,
      otp_recovery_codes: nil
    )
    self
  end

  # otpauth:// 链接：手机上的验证器 App 扫码或手动输入密钥都靠它
  def otp_provisioning_uri
    ROTP::TOTP.new(otp_secret, issuer: otp_issuer).provisioning_uri(email)
  end

  # 返回可直接嵌入页面的 <svg>；standalone: false 只给图形，外层由这里补齐
  def otp_qr_svg
    qr = RQRCode::QRCode.new(otp_provisioning_uri)
    module_size = 4
    # 四周留 2 个模块白边，否则部分扫码器识别不出
    offset = module_size * 2
    body = qr.as_svg(offset: offset, module_size: module_size, standalone: false)
    size = (qr.modules.size * module_size) + (offset * 2)

    %(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{size} #{size}" shape-rendering="crispEdges">#{body}</svg>)
  end

  # 确认启用：校验一次动态码后写入启用时间并生成恢复码，返回明文恢复码（只此一次）
  def confirm_otp!(code)
    return nil unless otp_configured?
    return nil if otp_enabled?

    timestamp = verify_otp_code(code, consume: false)
    return nil if timestamp.nil?

    codes = build_recovery_codes
    update_columns(
      otp_enabled_at: Time.current,
      # 记下这次用掉的动态码，避免同一验证码在有效期内被再次使用
      otp_last_used_at: Time.at(timestamp),
      otp_recovery_codes: digest_recovery_codes(codes).to_json
    )
    codes
  end

  # 关闭两步验证：清空全部字段（明文密钥不保留）
  def disable_otp!
    update_columns(otp_secret: nil, otp_enabled_at: nil, otp_last_used_at: nil, otp_recovery_codes: nil)
    self
  end

  # 重新生成恢复码，返回明文（只此一次）
  def regenerate_recovery_codes!
    codes = build_recovery_codes
    update_columns(otp_recovery_codes: digest_recovery_codes(codes).to_json)
    codes
  end

  # 校验 TOTP；consume 为 true 时写入最近使用时间，防止同一验证码重放。
  # 返回命中的时间戳（失败为 nil），确认启用时需要拿它写 otp_last_used_at。
  def verify_otp_code(code, consume: true)
    return nil if otp_secret.blank?

    value = code.to_s.strip
    return nil unless value.match?(/\A\d{6}\z/)

    timestamp = ROTP::TOTP.new(otp_secret, issuer: otp_issuer).verify(
      value,
      drift_behind: OTP_DRIFT_SECONDS,
      drift_ahead: OTP_DRIFT_SECONDS,
      after: consume ? otp_last_used_at&.to_i : nil
    )
    return nil if timestamp.nil?

    update_columns(otp_last_used_at: Time.at(timestamp)) if consume
    timestamp
  rescue ROTP::Base32::Base32Error
    # 数据库里的密钥异常时按校验失败处理，不抛 500
    nil
  end

  # 恢复码一次性使用：命中后立刻从库存中删除
  def verify_recovery_code!(code)
    digests = parsed_recovery_codes
    normalized = normalize_recovery_code(code)
    return false if digests.empty? || normalized.blank?

    index = digests.index { |digest| BCrypt::Password.new(digest) == normalized }
    return false if index.nil?

    digests.delete_at(index)
    update_columns(otp_recovery_codes: digests.to_json)
    true
  rescue BCrypt::Errors::InvalidHash
    false
  end

  # 封禁 = 禁用状态；banned_until 为空表示永久封禁
  def banned?
    disabled?
  end

  def ban_expired?
    banned? && banned_until.present? && banned_until <= Time.current
  end

  # 禁言不影响登录，只限制评论
  def muted?
    muted_until.present? && muted_until > Time.current
  end

  def ban_message
    return "账号已被禁用，请联系管理员" if banned_until.blank?

    "账号已被封禁至 #{banned_until.strftime('%Y-%m-%d %H:%M')}" \
      "#{ban_reason.present? ? "，原因：#{ban_reason}" : ''}"
  end

  def mute_message
    "你已被禁言至 #{muted_until.strftime('%Y-%m-%d %H:%M')}" \
      "#{mute_reason.present? ? "，原因：#{mute_reason}" : ''}"
  end

  # 封禁到期自动解禁；系统操作，审计日志的操作人为空
  def lift_expired_ban!
    return false unless ban_expired?

    before = { "status" => status, "banned_until" => banned_until.iso8601, "ban_reason" => ban_reason }
    transaction do
      update!(status: :enabled, banned_until: nil, ban_reason: nil)
      AdminAuditLog.create!(
        user: nil,
        action: "unban",
        target_type: "User",
        target_id: id,
        target_label: email,
        changeset: {
          "before" => before,
          "after" => { "status" => "enabled", "banned_until" => nil, "ban_reason" => nil }
        }
      )
    end
    true
  end

  # 超管跳过权限校验
  def super_admin?
    role_codes.include?(Role::SUPER_ADMIN_CODE)
  end

  def role_codes
    @role_codes ||= roles.pluck(:code)
  end

  # 只统计启用状态的角色与权限
  def permission_codes
    @permission_codes ||= if super_admin?
      Permission.active.pluck(:code).uniq
    else
      Permission
        .joins(role_permissions: { role: :user_roles })
        .where(user_roles: { user_id: id })
        .where(roles: { status: Role.statuses[:enabled] })
        .where(permissions: { status: Permission.statuses[:enabled] })
        .distinct
        .pluck(:code)
    end
  end

  # 无权限的菜单不会下发到前端
  def menu_permissions
    return Permission.active.menus.sorted if super_admin?

    Permission
      .active
      .menus
      .joins(role_permissions: { role: :user_roles })
      .where(user_roles: { user_id: id })
      .where(roles: { status: Role.statuses[:enabled] })
      .distinct
      .sorted
  end

  # 改角色后需手动清缓存，否则返回旧值
  def reload_permissions!
    @role_codes = nil
    @permission_codes = nil
    self
  end

  private

  # 恢复码明文形如 a1b2-c3d4，只展示一次
  def build_recovery_codes
    Array.new(OTP_RECOVERY_CODE_COUNT) { SecureRandom.hex(4).scan(/.{4}/).join("-") }
  end

  def digest_recovery_codes(codes)
    codes.map { |code| BCrypt::Password.create(normalize_recovery_code(code)) }
  end

  # 用户可能带着空格或横线输入，统一归一化后再比对
  def normalize_recovery_code(code)
    code.to_s.downcase.gsub(/[^a-z0-9]/, "")
  end

  def parsed_recovery_codes
    return [] if otp_recovery_codes.blank?

    JSON.parse(otp_recovery_codes)
  rescue JSON::ParserError
    []
  end

  def password_must_be_strong
    message = self.class.password_strength_error(password)
    errors.add(:password, message) if message
  end

  # 安全敏感变更：改密码、进入封禁状态
  def revoke_tokens_on_update?
    will_save_change_to_password_digest? || (will_save_change_to_status? && disabled?)
  end

  # 在同一个事务内递增版本号，避免密码已改、旧 token 仍可用的时间窗
  def revoke_issued_tokens
    self.token_version += 1
    # 改密 / 封禁后所有在线设备一并下线，避免设备列表里还留着能用的旧会话
    user_sessions.active.update_all(revoked_at: Time.current)
  end

  def sync_notes_author_name
    # 只同步展示字段，不触碰 updated_at，避免历史内容被改名操作顶到列表前面
    notes.update_all(author_name: name)
  end
end
