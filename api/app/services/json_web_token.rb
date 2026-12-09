require "jwt"

# JWT 的签发与校验。
# payload 明文可读，不能存放机密信息。
#
# 三类 token：
#   access  —— 短期（默认 2 小时），随每次请求放在 Authorization 头里
#   refresh —— 长期（默认 7 天），只用于换新的 access token，不能访问业务接口
#   otp     —— 一次性登录挑战票据，密码正确但还差两步验证时签发，换正式 token 用
class JsonWebToken
  ALGORITHM = "HS256".freeze
  ACCESS_TYPE = "access".freeze
  REFRESH_TYPE = "refresh".freeze
  OTP_TYPE = "otp".freeze

  class << self
    # 密钥优先取环境变量，未配置时回退 secret_key_base
    def secret_key
      ENV["JWT_SECRET"].presence || Rails.application.secret_key_base
    end

    def access_expire_in
      ENV.fetch("JWT_ACCESS_EXPIRE_HOURS", 2).to_i.hours
    end

    def refresh_expire_in
      ENV.fetch("JWT_REFRESH_EXPIRE_DAYS", 7).to_i.days
    end

    # 两步验证挑战票据有效期：只够输一次验证码，默认 5 分钟
    def otp_expire_in
      ENV.fetch("OTP_TOKEN_MINUTES", 5).to_i.minutes
    end

    # 兼容旧调用：默认签发 access token
    def expire_in
      access_expire_in
    end

    def encode(user_id, token_version: 0)
      encode_access(user_id, token_version: token_version)
    end

    # ver 是用户当前的 token 版本号：服务端比对不一致即视为已吊销
    # sid 是登录会话标识：用来支持单设备下线，otp 票据不带
    def encode_access(user_id, token_version: 0, sid: nil)
      build_token(user_id, type: ACCESS_TYPE, ttl: access_expire_in, token_version: token_version, sid: sid)
    end

    # jti 由调用方传入时可以记住它，用于 refresh token 轮换与重放识别
    def encode_refresh(user_id, token_version: 0, sid: nil, jti: SecureRandom.uuid)
      build_token(user_id, type: REFRESH_TYPE, ttl: refresh_expire_in, token_version: token_version, sid: sid, jti: jti)
    end

    # 挑战票据里带 ver：密码分期后改密会立刻作废尚未完成的验证流程
    def encode_otp(user_id, token_version: 0)
      build_token(user_id, type: OTP_TYPE, ttl: otp_expire_in, token_version: token_version)
    end

    # 升级前签发的 token 没有 ver 字段，按 0 处理，避免上线瞬间全员掉线
    def token_version_of(payload)
      payload[:ver].to_i
    end

    def decode(token, type: ACCESS_TYPE)
      body, = JWT.decode(token, secret_key, true, algorithm: ALGORITHM)
      payload = body.with_indifferent_access

      # refresh token 不能当 access token 用，反之亦然
      raise AuthError, "登录凭证类型不正确" unless payload[:type] == type

      payload
    rescue JWT::ExpiredSignature
      # 统一翻译成项目的 AuthError，控制器层无需认识 JWT 库
      raise AuthError, "登录已过期，请重新登录"
    rescue JWT::DecodeError
      raise AuthError, "登录凭证无效，请重新登录"
    end

    private

    def build_token(user_id, type:, ttl:, token_version: 0, sid: nil, jti: SecureRandom.uuid)
      now = Time.current
      payload = {
        user_id: user_id,
        type: type,
        jti: jti,
        iat: now.to_i,
        exp: (now + ttl).to_i,
        ver: token_version.to_i
      }
      payload[:sid] = sid if sid.present?
      JWT.encode(payload, secret_key, ALGORITHM)
    end
  end
end
