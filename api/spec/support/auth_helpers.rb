module AuthHelpers
  # 手工构造 token 或需要验证会话行为时，先建一条登录会话
  def session_for(user)
    user.user_sessions.create!(sid: SecureRandom.uuid, ip: "127.0.0.1", last_seen_at: Time.current)
  end

  def auth_headers(user)
    # 高权限账号强制绑定两步验证：测试里直接造一条 Passkey 设备凭证，
    # 免去每个用例都走一遍 WebAuthn 注册流程；强制策略本身单独覆盖。
    if user.strong_auth_required?
      user.webauthn_credentials.create!(
        external_id: "test-credential-#{user.id}",
        public_key: "test-public-key",
        sign_count: 0
      )
    end

    session = session_for(user)
    token = JsonWebToken.encode_access(user.id, token_version: user.token_version, sid: session.sid)
    { "Authorization" => "Bearer #{token}" }
  end

  def json_body
    JSON.parse(response.body)
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
