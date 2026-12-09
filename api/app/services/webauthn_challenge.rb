# Passkey 挑战票据：把 challenge 与用户、用途一起签名，服务端无需保存状态。
# 有效期 5 分钟；客户端必须原样回传，被篡改、过期或用途不符都会解不开。
class WebauthnChallenge
  TTL = 5.minutes
  # 注册（个人中心绑定设备）与登录（后台免密登录）分开，票据不能混用
  PURPOSE_REGISTRATION = "registration".freeze
  PURPOSE_AUTHENTICATION = "authentication".freeze

  class << self
    def generate(purpose:, user:, challenge:)
      verifier.generate(
        { "purpose" => purpose, "user_id" => user.id, "challenge" => challenge },
        expires_in: TTL,
        purpose: purpose
      )
    end

    # 解出 challenge 与用户；无效（过期 / 篡改 / 用途不符）时返回 nil
    def decode(token, purpose:)
      return nil if token.blank?

      data = verifier.verify(token, purpose: purpose)
      return nil unless data.is_a?(Hash)
      return nil if data["user_id"].blank? || data["challenge"].blank?

      data
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    private

    def verifier
      Rails.application.message_verifier(:webauthn_challenge)
    end
  end
end
