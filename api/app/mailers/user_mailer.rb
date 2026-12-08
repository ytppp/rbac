# 业务邮件：目前只有找回密码，后续邮箱验证可以继续加方法
class UserMailer < ApplicationMailer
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
