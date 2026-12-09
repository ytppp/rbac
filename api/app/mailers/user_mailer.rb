# 业务邮件：找回密码、异常登录提醒、安全操作通知
class UserMailer < ApplicationMailer
  # 安全通知统一入口：改密 / 换邮箱 / Passkey 变更后异步发信，
  # 开关关闭或投递异常都不影响主流程。
  def self.notify_security(user, title, detail, to: nil)
    return if ENV.fetch("SECURITY_NOTICE_ENABLED", "true") == "false"

    security_notice(user, title: title, detail: detail, to: to).deliver_later
  rescue StandardError => e
    Rails.logger.warn("[security_notice] 安全通知邮件投递失败：#{e.class}: #{e.message}")
  end

  # 安全操作通知：to 默认为当前邮箱；换邮箱场景传旧邮箱，
  # 保证原邮箱主人能收到「邮箱被改」的提醒。
  def security_notice(user, title:, detail:, to: nil)
    @user = user
    @title = title
    @detail = detail
    @occurred_at = Time.current.strftime("%Y-%m-%d %H:%M")

    mail(to: to.presence || user.email, subject: "行迹账号安全提醒：#{title}")
  end

  # 异常登录提醒：新设备 / 新 IP 登录成功后异步发出，正文带上命中的异常原因
  def login_alert(log, reasons)
    @user = log.user
    @reasons = reasons
    @ip = log.ip.presence || "未知"
    @device = log.user_agent.presence || "未知设备"
    @login_at = log.created_at.strftime("%Y-%m-%d %H:%M")

    mail(to: log.email, subject: "你的行迹账号有新的登录活动")
  end

  # 重置密码：链接里带 Rails 签名 token，30 分钟内有效
  def password_reset(user, token)
    @user = user
    @expires_in_minutes = 30
    @reset_url = "#{site_base}/reset-password?token=#{token}"

    mail(to: user.email, subject: "重置你的行迹密码")
  end

  private

  # 前端站点地址：优先 SITE_BASE，本地开发回退到 app 端口
  def site_base
    ENV.fetch("SITE_BASE", "http://localhost:3001").sub(%r{/+\z}, "")
  end
end
