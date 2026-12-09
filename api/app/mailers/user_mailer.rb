# 业务邮件：找回密码、异常登录提醒
class UserMailer < ApplicationMailer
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
