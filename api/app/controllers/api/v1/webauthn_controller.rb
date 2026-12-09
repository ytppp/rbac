# Passkey（WebAuthn）接口：个人中心绑定 / 解绑设备，后台免密登录。
# 登录流程是「下发挑战 -> 设备私钥签名 -> 服务端验签」，
# 凭证本身已包含设备持有与本地生物识别 / PIN，因此不再叠加 TOTP 动态码。
module Api
  module V1
    class WebauthnController < BaseController
      # 登录相关接口未登录可访问
      skip_before_action :authenticate_user!, only: %i[authentication_options authenticate]
      before_action :throttle_webauthn!, only: %i[authentication_options authenticate]

      # 单账号最多绑定的设备数，避免随便堆积
      MAX_CREDENTIALS = 5

      # POST /api/v1/profile/passkeys/options
      # 生成注册挑战：带上当前用户信息与已绑定凭证，避免同一设备重复绑定
      def registration_options
        if current_user.webauthn_credentials.count >= MAX_CREDENTIALS
          return render_error(:unprocessable_content, "最多绑定 #{MAX_CREDENTIALS} 个 Passkey，请先解绑不用的设备")
        end

        options = WebAuthn::Credential.options_for_create(
          user: {
            id: current_user.id.to_s,
            name: current_user.email,
            display_name: current_user.name
          },
          exclude: current_user.webauthn_credentials.pluck(:external_id),
          authenticator_selection: { resident_key: "preferred", user_verification: "preferred" }
        )

        render json: options_payload(options, WebauthnChallenge::PURPOSE_REGISTRATION, current_user)
      end

      # POST /api/v1/profile/passkeys
      # 校验注册断言并落库；公钥与签名计数器保存在服务端
      def create
        data = WebauthnChallenge.decode(params[:challenge_token], purpose: WebauthnChallenge::PURPOSE_REGISTRATION)
        if data.nil? || data["user_id"] != current_user.id
          return render_error(:unprocessable_content, "验证已失效，请重新操作")
        end

        credential = WebAuthn::Credential.from_create(credential_params)
        credential.verify(data["challenge"])

        record = current_user.webauthn_credentials.create!(
          external_id: credential.id,
          public_key: credential.public_key,
          sign_count: credential.sign_count,
          nickname: params[:nickname].presence || "Passkey #{Time.current.strftime('%m-%d %H:%M')}"
        )
        UserMailer.notify_security(
          current_user,
          "绑定了新的 Passkey",
          "你的账号新增了 Passkey 设备「#{record.nickname}」，之后可以用它免密登录后台。如非本人操作，请立即解绑并修改密码。"
        )
        SecurityEvent.record!(
          user: current_user, action: "passkey_add", detail: record.nickname, ip: request.remote_ip
        )

        render json: credential_json(record), status: :created
      rescue WebAuthn::Error => e
        render_error(:unprocessable_content, "Passkey 绑定失败：#{e.message}")
      rescue ActiveRecord::RecordNotUnique
        render_error(:unprocessable_content, "该设备已绑定过 Passkey")
      end

      # GET /api/v1/profile/passkeys
      def index
        render json: {
          items: current_user.webauthn_credentials.recent.map { |record| credential_json(record) },
          max: MAX_CREDENTIALS
        }
      end

      # DELETE /api/v1/profile/passkeys/:id
      # 解绑设备；密码登录始终保留，删掉最后一个 Passkey 也不会锁死账号
      def destroy
        record = current_user.webauthn_credentials.find(params[:id])
        nickname = record.nickname
        record.destroy!
        UserMailer.notify_security(
          current_user,
          "解绑了 Passkey",
          "你的账号解绑了 Passkey 设备「#{nickname}」，该设备今后无法免密登录。如非本人操作，请立即修改密码。"
        )
        SecurityEvent.record!(user: current_user, action: "passkey_remove", detail: nickname, ip: request.remote_ip)

        render json: { message: "已解绑该 Passkey" }
      end

      # POST /api/v1/auth/passkey/options
      # 用邮箱找到账号并下发登录挑战，只返回该账号已绑定的凭证
      def authentication_options
        user = User.find_by(email: params[:email].to_s.strip.downcase)
        if user.nil? || user.webauthn_credentials.empty?
          return render_error(:unprocessable_content, "该账号未绑定 Passkey，请使用密码登录")
        end

        options = WebAuthn::Credential.options_for_get(
          allow: user.webauthn_credentials.pluck(:external_id),
          user_verification: "preferred"
        )

        render json: options_payload(options, WebauthnChallenge::PURPOSE_AUTHENTICATION, user)
      end

      # POST /api/v1/auth/passkey/verify
      # 校验登录断言：签名、挑战、来源都由 webauthn gem 负责
      def authenticate
        data = WebauthnChallenge.decode(params[:challenge_token], purpose: WebauthnChallenge::PURPOSE_AUTHENTICATION)
        return render_error(:unprocessable_content, "验证已失效，请重新尝试") if data.nil?

        user = User.find_by(id: data["user_id"])
        return render_error(:unprocessable_content, "验证已失效，请重新尝试") if user.nil?

        credential = WebAuthn::Credential.from_get(credential_params)
        record = user.webauthn_credentials.find_by(external_id: credential.id)
        return passkey_failure(user, "该 Passkey 已解绑，请使用密码登录") if record.nil?

        # sign_count 必须单调递增，可识别被克隆的认证器
        credential.verify(
          data["challenge"],
          public_key: record.public_key,
          sign_count: record.sign_count
        )
        record.update!(sign_count: credential.sign_count, last_used_at: Time.current)

        user.lift_expired_ban!
        if user.disabled?
          LoginLog.record_failure(
            email: user.email,
            ip: request.remote_ip,
            user_agent: request.user_agent,
            user: user,
            reason: "账号已被封禁"
          )
          return render_error(:forbidden, user.ban_message)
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
        SecurityEvent.record!(user: user, action: "login", detail_code: "passkey_login", ip: request.remote_ip)

        render json: session_payload(user, session)
      rescue WebAuthn::Error
        passkey_failure(user, "Passkey 验证失败，请重试或使用密码登录")
      end

      private

      def throttle_webauthn!
        # 挑战与验签都按 IP 限流，避免被批量尝试
        throttle!(key: "auth/passkey", limit: 10, period: 1.minute)
      end

      # 浏览器回传的凭证对象是嵌套结构，原样交给 webauthn gem 解析
      def credential_params
        params.require(:credential).to_unsafe_h
      end

      def options_payload(options, purpose, user)
        {
          options: options.as_json,
          challenge_token: WebauthnChallenge.generate(purpose: purpose, user: user, challenge: options.challenge)
        }
      end

      def credential_json(record)
        {
          id: record.id,
          nickname: record.nickname,
          last_used_at: record.last_used_at&.iso8601,
          created_at: record.created_at.iso8601
        }
      end

      # 验签失败统一记一条失败日志，后台登录日志里能直接看到
      def passkey_failure(user, message)
        LoginLog.record_failure(
          email: user.email,
          ip: request.remote_ip,
          user_agent: request.user_agent,
          user: user,
          reason: "Passkey 校验失败"
        )
        render_error(:unprocessable_content, message)
      end
    end
  end
end
