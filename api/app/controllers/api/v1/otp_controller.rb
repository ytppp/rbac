# 个人两步验证（TOTP）接口：只操作当前登录用户，无需额外权限。
# 社区端 app 不走这里，后台账号在个人中心自助开启。
module Api
  module V1
    class OtpController < BaseController
      before_action :throttle_otp!, only: %i[confirm destroy recovery_codes]

      # POST /api/v1/profile/otp/setup
      # 生成（或重新生成）待确认的密钥，返回密钥、otpauth 链接与二维码
      def setup
        return render_error(:unprocessable_content, "两步验证已启用，如需更换请先关闭") if current_user.otp_enabled?

        current_user.reset_otp_secret!

        render json: {
          secret: current_user.otp_secret,
          otpauth_url: current_user.otp_provisioning_uri,
          qr_svg: current_user.otp_qr_svg
        }
      end

      # POST /api/v1/profile/otp/confirm
      # 输入验证器上的 6 位动态码确认启用；恢复码明文只在这次响应里出现
      def confirm
        return render_error(:unprocessable_content, "请先获取密钥") unless current_user.otp_configured?
        return render_error(:unprocessable_content, "两步验证已启用") if current_user.otp_enabled?

        codes = current_user.confirm_otp!(params[:code])
        return render_error(:unprocessable_content, "验证码错误或已失效，请重试") if codes.nil?

        SecurityEvent.record!(user: current_user, action: "otp_enable", ip: request.remote_ip)
        render json: { message: "两步验证已启用", recovery_codes: codes }
      end

      # DELETE /api/v1/profile/otp
      # 关闭两步验证：密码 + 动态码（或恢复码）双重校验
      def destroy
        return render_error(:unprocessable_content, "两步验证未启用") unless current_user.otp_enabled?
        return if identity_verified? == false

        current_user.disable_otp!
        UserMailer.notify_security(
          current_user,
          "两步验证已关闭",
          "你的账号刚刚关闭了两步验证，登录后台将只校验密码。如非本人操作，请立即重新开启并修改密码。"
        )
        SecurityEvent.record!(user: current_user, action: "otp_disable", ip: request.remote_ip)
        render json: { message: "两步验证已关闭" }
      end

      # POST /api/v1/profile/otp/recovery_codes
      # 重新生成恢复码，旧恢复码全部作废
      def recovery_codes
        return render_error(:unprocessable_content, "两步验证未启用") unless current_user.otp_enabled?
        return if identity_verified? == false

        codes = current_user.regenerate_recovery_codes!
        UserMailer.notify_security(
          current_user,
          "恢复码已重新生成",
          "你的账号重新生成了两步验证恢复码，旧的恢复码已全部作废。如非本人操作，请立即修改密码。"
        )
        SecurityEvent.record!(user: current_user, action: "otp_recovery", ip: request.remote_ip)
        render json: { message: "恢复码已重新生成", recovery_codes: codes }
      end

      private

      def throttle_otp!
        # 这里都在校验密码 / 动态码，按 IP 限流兜住暴力尝试
        throttle!(key: "profile/otp", limit: 10, period: 1.minute)
      end

      # 校验当前密码 + 动态码（或恢复码）；不通过时已写好响应并返回 false
      def identity_verified?
        unless current_user.authenticate(params[:password].to_s)
          render_error(:unprocessable_content, "密码不正确")
          return false
        end

        code = params[:code].to_s.strip
        return true if current_user.verify_otp_code(code) || current_user.verify_recovery_code!(code)

        render_error(:unprocessable_content, "验证码错误或已失效")
        false
      end
    end
  end
end
