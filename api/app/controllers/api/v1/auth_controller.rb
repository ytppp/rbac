# 认证接口：登录、注册、登出、获取当前用户信息。
module Api
  module V1
    class AuthController < BaseController
      skip_before_action :authenticate_user!, only: %i[login register refresh otp_verify]
      # 登录 / 注册加限流，避免被撞库或刷注册
      before_action :throttle_login!, only: :login
      before_action :throttle_register!, only: :register
      before_action :throttle_refresh!, only: :refresh
      before_action :throttle_otp_verify!, only: :otp_verify

      # POST /api/v1/auth/login
      def login
        email = params[:email].to_s.strip.downcase
        user = User.find_by(email: email)
        request_meta = {
          email: email,
          ip: request.remote_ip,
          user_agent: request.user_agent
        }

        # 不区分「用户不存在」和「密码错误」，避免被用来探测已注册邮箱
        unless user&.authenticate(params[:password].to_s)
          LoginLog.record_failure(
            **request_meta,
            user: user,
            reason: user ? "密码错误" : "账号不存在"
          )
          return render_error(:unauthorized, "邮箱或密码错误")
        end

        # 临时封禁到期后先自动解禁，再判断是否仍被禁用
        user.lift_expired_ban!
        if user.disabled?
          LoginLog.record_failure(**request_meta, user: user, reason: "账号已被封禁")
          return render_error(:forbidden, user.ban_message)
        end

        # 后台（admin）启用两步验证的账号：密码正确也不直接发 token，
        # 先返回一次性挑战票据，等验证码校验通过再签发。社区端不受影响。
        if otp_challenge_required?(user)
          return render json: {
            otp_required: true,
            otp_token: JsonWebToken.encode_otp(user.id, token_version: user.token_version)
          }
        end

        # 先建会话拿到 sid，登录日志才能和具体设备对上
        session = start_session(user)

        LoginLog.record_success(**request_meta, user: user, sid: session.sid)
        user.update_column(:last_login_at, Time.current)
        SecurityEvent.record!(user: user, action: "login", detail_code: "password_login", ip: request.remote_ip)

        render json: session_payload(user, session)
      end

      # POST /api/v1/auth/otp/verify
      # 用登录时拿到的挑战票据 + 动态码（或恢复码）换取正式 token
      def otp_verify
        payload = JsonWebToken.decode(params[:otp_token].to_s, type: JsonWebToken::OTP_TYPE)
        user = User.find_by(id: payload[:user_id])

        return render_error(:unauthorized, "验证已失效，请重新登录") if user.nil?

        user.lift_expired_ban!
        return render_error(:forbidden, user.ban_message) if user.disabled?
        # 票据签发后改密 / 封禁会让 ver 变化；关闭两步验证或环境开关关闭后也不能继续走这条通道
        return render_error(:unauthorized, "登录状态已失效，请重新登录") unless token_version_match?(user, payload)
        return render_error(:unauthorized, "验证已失效，请重新登录") unless user.otp_login_required?

        code = params[:code].to_s.strip
        unless user.verify_otp_code(code) || user.verify_recovery_code!(code)
          LoginLog.record_failure(
            email: user.email,
            ip: request.remote_ip,
            user_agent: request.user_agent,
            user: user,
            reason: "两步验证码错误"
          )
          return render_error(:unprocessable_content, "验证码错误或已失效")
        end

        session = start_session(user)

        LoginLog.record_success(
          email: user.email,
          ip: request.remote_ip,
          user_agent: request.user_agent,
          user: user,
          sid: session.sid
        )
        user.update_column(:last_login_at, Time.current)
        SecurityEvent.record!(user: user, action: "login", detail_code: "otp_login", ip: request.remote_ip)

        render json: session_payload(user, session)
      end

      # POST /api/v1/auth/register
      # 内容社区注册：创建账号并自动分配「注册用户」角色，返回 token 直接登录
      def register
        attributes = params.permit(:name, :email, :password, :password_confirmation)

        name = attributes[:name].to_s.strip
        email = attributes[:email].to_s.strip.downcase
        password = attributes[:password].to_s
        confirmation = attributes[:password_confirmation].to_s

        return render_error(:unprocessable_content, "请填写昵称") if name.blank?
        return render_error(:unprocessable_content, "请填写邮箱") if email.blank?
        return render_error(:unprocessable_content, "邮箱格式不正确") unless email.match?(URI::MailTo::EMAIL_REGEXP)
        return render_error(:unprocessable_content, "昵称最多 50 个字符") if name.length > 50
        strength_error = User.password_strength_error(password)
        return render_error(:unprocessable_content, strength_error) if strength_error
        return render_error(:unprocessable_content, "两次输入的密码不一致") if password != confirmation
        return render_error(:unprocessable_content, "该邮箱已注册，请直接登录") if User.exists?(email: email)

        role = Role.find_by(code: Role::REGISTERED_USER_CODE)
        return render_error(:unprocessable_content, "注册角色未初始化，请联系管理员") if role.nil?

        user = User.new(name: name, email: email, password: password, password_confirmation: confirmation)
        User.transaction do
          user.save!
          user.roles << role
        end

        # 注册即视为一次登录，方便 app 直接进入已登录状态
        user.update_column(:last_login_at, Time.current)
        user.reload_permissions!
        SecurityEvent.record!(user: user, action: "login", detail_code: "register_login", ip: request.remote_ip)

        render json: session_payload(user, start_session(user)), status: :created
      rescue ActiveRecord::RecordNotUnique
        # 并发注册同一邮箱时，数据库唯一索引会兜底
        render_error(:unprocessable_content, "该邮箱已注册，请直接登录")
      end

      # DELETE /api/v1/auth/logout
      def logout
        # 会话机制上线后登出可以真正吊销服务端凭证：只下线当前设备，其他设备不受影响
        current_session&.revoke!
        render json: { message: "已退出登录" }
      end

      # POST /api/v1/auth/refresh
      # 用长效 refresh token 换一对新 token：沿用同一会话，旧 refresh 票据随即失效
      def refresh
        payload = JsonWebToken.decode(params[:refresh_token].to_s, type: JsonWebToken::REFRESH_TYPE)
        user = User.find_by(id: payload[:user_id])

        return render_error(:unauthorized, "登录已失效，请重新登录") if user.nil?

        user.lift_expired_ban!
        return render_error(:forbidden, user.ban_message) if user.disabled?
        # refresh token 同样受版本号约束：改密 / 封禁后旧 refresh token 不能续期
        unless JsonWebToken.token_version_of(payload) == user.token_version.to_i
          return render_error(:unauthorized, "登录状态已失效，请重新登录")
        end
        # 会话被下线后不能让 refresh token 起死回生
        session = active_session_for(user, payload)
        return render_error(:unauthorized, "登录状态已失效，请重新登录") if session.nil?

        # refresh token 轮换：正常续期后旧票据立刻作废。
        # 旧票据再次出现说明可能被复制，按凭证泄露处理，直接下线这台设备。
        unless session.refresh_token_valid?(payload[:jti])
          session.revoke!
          return render_error(:unauthorized, "登录状态已失效，请重新登录")
        end

        session.touch_seen!
        render json: session_payload(user, session)
      end

      # GET /api/v1/auth/me
      def me
        render json: {
          user: UserSerializer.render(current_user),
          roles: current_user.role_codes,
          permissions: current_user.permission_codes,
          otp_setup_required: current_user.otp_setup_required?
        }
      end

      private

      def throttle_login!
        throttle!(key: "auth/login", limit: 15, period: 1.minute)
      end

      def throttle_register!
        throttle!(key: "auth/register", limit: 5, period: 10.minutes)
      end

      def throttle_refresh!
        throttle!(key: "auth/refresh", limit: 20, period: 1.minute)
      end

      def throttle_otp_verify!
        # 同一张挑战票据最多试 10 次，避免拿到票据后暴力枚举 6 位动态码
        digest = Digest::SHA256.hexdigest(params[:otp_token].to_s)
        throttle!(key: "auth/otp_verify:#{digest[0, 16]}", limit: 10, period: 5.minutes)
      end

      # 只有后台登录、账号已启用两步验证且总开关打开时才拦截；
      # 社区端（app）与开发环境保持原样
      def otp_challenge_required?(user)
        params[:client].to_s == "admin" && user.otp_login_required?
      end
    end
  end
end
