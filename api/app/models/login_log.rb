# 登录日志：记录每次登录成功 / 失败，并标记异常（新 IP、新设备、短时间多次失败）。
class LoginLog < ApplicationRecord
  FAILURE_WINDOW = 10.minutes
  FAILURE_THRESHOLD = 5

  belongs_to :user, optional: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :successful, -> { where(success: true) }
  scope :failed, -> { where(success: false) }
  scope :abnormal_only, -> { where(abnormal: true) }
  # 待办角标只统计还没被确认处理过的异常登录
  scope :unhandled_abnormal, -> { abnormal_only.where(handled_at: nil) }

  scope :search, ->(keyword) {
    next all if keyword.blank?

    pattern = "%#{sanitize_sql_like(keyword.to_s.strip)}%"
    where("login_logs.email ILIKE :pattern OR login_logs.ip ILIKE :pattern", pattern: pattern)
  }

  class << self
    # 登录成功：对比历史 IP / 设备与近期失败次数，异常时给用户发站内信。
    # sid 指向本次登录创建的设备会话，后台可据此直接下线该设备。
    def record_success(user:, email:, ip:, user_agent:, sid: nil)
      reasons = abnormality_reasons(user, ip, user_agent)
      log = create!(
        user: user,
        email: email,
        ip: ip,
        user_agent: user_agent,
        sid: sid,
        success: true,
        abnormal: reasons.any?,
        abnormal_reason: reasons.presence&.join("；")
      )
      notify_abnormal(user, log, reasons) if reasons.any?
      send_login_alert(log, reasons) if reasons.any?
      log
    end

    # 登录失败：短时间内连续失败达到阈值时标记异常，并提醒已存在的账号
    def record_failure(user:, email:, ip:, user_agent:, reason:)
      failures = failed.where(email: email).where("created_at >= ?", FAILURE_WINDOW.ago).count + 1
      abnormal = failures >= FAILURE_THRESHOLD

      log = create!(
        user: user,
        email: email,
        ip: ip,
        user_agent: user_agent,
        success: false,
        failure_reason: reason,
        abnormal: abnormal,
        abnormal_reason: abnormal ? "短时间内连续登录失败 #{failures} 次" : nil
      )

      if abnormal && user && failures == FAILURE_THRESHOLD
        Notification.create!(
          user_id: user.id,
          action: "system",
          title: "异常登录提醒",
          body: "你的账号在 #{(FAILURE_WINDOW / 60).to_i} 分钟内连续登录失败 #{failures} 次。如非本人操作，请尽快修改密码。"
        )
      end

      log
    end

    private

    def abnormality_reasons(user, ip, user_agent)
      reasons = []
      # 只看最近 90 天的成功记录，太久远的历史不参与判断
      prior = successful.where(user_id: user.id).where("created_at >= ?", 90.days.ago)

      if prior.exists?
        reasons << "首次使用该 IP 登录" if ip.present? && !prior.where(ip: ip).exists?
        reasons << "首次使用该设备登录" if user_agent.present? && !prior.where(user_agent: user_agent).exists?
      end

      failures = failed.where(user_id: user.id).where("created_at >= ?", FAILURE_WINDOW.ago).count
      reasons << "短时间内多次登录失败（#{failures} 次）后成功" if failures >= 3
      reasons
    end

    def notify_abnormal(user, log, reasons)
      Notification.create!(
        user_id: user.id,
        action: "system",
        title: "异常登录提醒",
        body: "检测到你的账号于 #{log.created_at.strftime('%Y-%m-%d %H:%M')} 从 IP #{log.ip.presence || '未知'} 登录：#{reasons.join('；')}。如非本人操作，请立即修改密码。"
      )
    end

    # 异常登录邮件提醒：异步投递，发不出去也不影响本次登录
    def send_login_alert(log, reasons)
      return if ENV.fetch("LOGIN_ALERT_ENABLED", "true") == "false"

      UserMailer.login_alert(log, reasons).deliver_later
    rescue StandardError => e
      Rails.logger.warn("[login_alert] 异常登录邮件投递失败：#{e.class}: #{e.message}")
    end
  end
end
