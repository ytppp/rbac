# 登录设备会话：一个用户可以有多个在线设备，每个会话对应一组 JWT
class UserSession < ApplicationRecord
  belongs_to :user

  scope :active, -> { where(revoked_at: nil) }
  scope :recent, -> { order(last_seen_at: :desc, created_at: :desc) }

  # 活跃时间按分钟节流，避免每个请求都写一次库
  TOUCH_INTERVAL = 1.minute
  # 已撤销会话保留一段时间便于安全追查，到期后物理删除
  REVOKED_RETENTION = 30.days

  # 清理失效会话，交给每日定时任务调用：
  #   - 撤销记录按保留期淘汰
  #   - 活动会话超过 refresh 有效期没被请求，说明再也无法续期，直接删除
  # 返回删除条数，便于任务日志与测试断言
  def self.purge!(revoked_before: REVOKED_RETENTION.ago, idle_before: JsonWebToken.refresh_expire_in.ago)
    revoked = where.not(revoked_at: nil).where("revoked_at < ?", revoked_before).delete_all
    idle = active.where("COALESCE(last_seen_at, created_at) < ?", idle_before).delete_all

    { revoked: revoked, idle: idle }
  end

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

  # refresh token 指纹：只存 jti 的 SHA256，不落明文票据
  def self.digest_jti(jti)
    Digest::SHA256.hexdigest(jti.to_s)
  end

  # 校验续期票据是否为当前有效的那一张。
  # 指纹为空说明是轮换机制上线前签发的旧票据，允许一次并在续期后进入轮换。
  def refresh_token_valid?(jti)
    return true if refresh_token_digest.blank?
    return false if jti.blank?

    ActiveSupport::SecurityUtils.secure_compare(refresh_token_digest, self.class.digest_jti(jti))
  end

  def rotate_refresh_token!(jti)
    update_column(:refresh_token_digest, self.class.digest_jti(jti))
  end
end
