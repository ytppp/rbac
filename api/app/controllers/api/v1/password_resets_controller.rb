# 找回密码：申请重置邮件 + 用邮件里的 token 设置新密码
module Api
  module V1
    class PasswordResetsController < BaseController
      skip_before_action :authenticate_user!, only: %i[create update]
      before_action :throttle_forgot!, only: :create
      before_action :throttle_reset!, only: :update

      # 重置链接有效期，与模板文案保持一致
      TOKEN_TTL = 30.minutes

      # POST /api/v1/auth/password/forgot
      def create
        email = params[:email].to_s.strip.downcase
        user = User.find_by(email: email) if email.present?

        if user
          token = user.signed_id(purpose: :password_reset, expires_in: TOKEN_TTL)
          UserMailer.password_reset(user, token).deliver_later
        end

        # 不区分邮箱是否存在，避免被用来探测已注册账号
        render json: { message: "如果该邮箱已注册，重置邮件会在几分钟内送达" }
      end

      # POST /api/v1/auth/password/reset
      def update
        user = User.find_signed(params[:token].to_s, purpose: :password_reset)
        return render_error(:unprocessable_content, "链接已失效，请重新获取重置邮件") if user.nil?

        password = params[:password].to_s
        confirmation = params[:password_confirmation].to_s
        strength_error = User.password_strength_error(password)
        return render_error(:unprocessable_content, strength_error) if strength_error
        return render_error(:unprocessable_content, "两次输入的密码不一致") if password != confirmation

        user.password = password
        user.password_confirmation = confirmation
        return render_error(:unprocessable_content, user.errors.full_messages.first) unless user.save

        # 改密码会递增 token_version，已签发的 access / refresh token 立即失效
        UserMailer.notify_security(
          user,
          "登录密码已重置",
          "你的账号通过邮箱验证重置了登录密码，所有已登录设备已下线。如非本人操作，请立即联系管理员。"
        )
        SecurityEvent.record!(user: user, action: "password_reset", ip: request.remote_ip)
        render json: { message: "密码已重置，请用新密码登录" }
      end

      private

      def throttle_forgot!
        throttle!(key: "auth/password/forgot", limit: 5, period: 10.minutes)
      end

      def throttle_reset!
        throttle!(key: "auth/password/reset", limit: 10, period: 10.minutes)
      end
    end
  end
end
