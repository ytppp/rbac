module AuthHelpers
  def auth_headers(user)
    # 高权限账号强制绑定两步验证：测试里直接标记为已启用，
    # 免去每个用例都走一遍扫码绑定流程；强制策略本身由 otp_spec 手工构造 token 覆盖。
    if user.otp_setup_required?
      user.update_columns(otp_secret: ROTP::Base32.random, otp_enabled_at: Time.current)
    end

    token = JsonWebToken.encode_access(user.id, token_version: user.token_version)
    { "Authorization" => "Bearer #{token}" }
  end

  def json_body
    JSON.parse(response.body)
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
