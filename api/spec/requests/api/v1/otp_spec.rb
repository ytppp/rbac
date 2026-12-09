require "rails_helper"

RSpec.describe "Api::V1::Otp", type: :request do
  let(:user) { create(:user, email: "otp_user@example.com", password: "Password@123") }

  # 走一遍「生成密钥 -> 确认启用」，返回明文恢复码；清掉重放标记便于登录用例复用当前动态码
  def enable_otp!(target)
    target.reset_otp_secret!
    codes = target.confirm_otp!(ROTP::TOTP.new(target.otp_secret).now)
    target.update_column(:otp_last_used_at, nil)
    target.reload
    codes
  end

  def current_code(target = user)
    ROTP::TOTP.new(target.reload.otp_secret).now
  end

  describe "POST /api/v1/profile/otp/setup" do
    it "返回密钥、otpauth 链接与二维码 SVG，且仍处于未启用状态" do
      post "/api/v1/profile/otp/setup", headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json_body["secret"]).to be_present
      expect(json_body["otpauth_url"]).to include("otpauth://totp/")
      expect(json_body["qr_svg"]).to include("<svg")
      expect(user.reload.otp_secret).to eq(json_body["secret"])
      expect(user.otp_enabled?).to be false
    end

    it "未登录时返回 401" do
      post "/api/v1/profile/otp/setup"

      expect(response).to have_http_status(:unauthorized)
    end

    it "已启用时拒绝重新生成密钥" do
      enable_otp!(user)

      post "/api/v1/profile/otp/setup", headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "POST /api/v1/profile/otp/confirm" do
    it "动态码正确时启用并返回恢复码明文，库里只留摘要" do
      post "/api/v1/profile/otp/setup", headers: auth_headers(user)

      post "/api/v1/profile/otp/confirm", params: { code: current_code }, headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json_body["recovery_codes"].size).to eq(User::OTP_RECOVERY_CODE_COUNT)
      expect(user.reload.otp_enabled?).to be true
      expect(user.otp_recovery_codes).not_to include(json_body["recovery_codes"].first)
    end

    it "动态码错误时返回 422 且不启用" do
      post "/api/v1/profile/otp/setup", headers: auth_headers(user)

      post "/api/v1/profile/otp/confirm", params: { code: "000000" }, headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.otp_enabled?).to be false
    end
  end

  describe "后台登录的两步验证" do
    let(:login_params) { { email: user.email, password: "Password@123" } }

    # 先走密码登录拿挑战票据
    def challenge_token
      post "/api/v1/auth/login", params: login_params.merge(client: "admin")
      json_body["otp_token"]
    end

    it "密码正确时只返回挑战票据，不签发 token" do
      enable_otp!(user)

      post "/api/v1/auth/login", params: login_params.merge(client: "admin")

      expect(response).to have_http_status(:ok)
      expect(json_body["otp_required"]).to be true
      expect(json_body["otp_token"]).to be_present
      expect(json_body["access_token"]).to be_nil
    end

    it "社区端登录不要求两步验证" do
      enable_otp!(user)

      post "/api/v1/auth/login", params: login_params

      expect(response).to have_http_status(:ok)
      expect(json_body["access_token"]).to be_present
    end

    it "动态码正确时换取正式 token" do
      enable_otp!(user)
      token = challenge_token

      post "/api/v1/auth/otp/verify", params: { otp_token: token, code: current_code }

      expect(response).to have_http_status(:ok)
      expect(json_body["access_token"]).to be_present
      expect(json_body["user"]["id"]).to eq(user.id)
    end

    it "动态码错误时返回 422" do
      enable_otp!(user)
      token = challenge_token

      post "/api/v1/auth/otp/verify", params: { otp_token: token, code: "000000" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body["access_token"]).to be_nil
    end

    it "同一动态码不能重放" do
      enable_otp!(user)
      token = challenge_token
      code = current_code

      post "/api/v1/auth/otp/verify", params: { otp_token: token, code: code }
      expect(response).to have_http_status(:ok)

      post "/api/v1/auth/otp/verify", params: { otp_token: challenge_token, code: code }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "恢复码只能用一次" do
      codes = enable_otp!(user)

      post "/api/v1/auth/otp/verify", params: { otp_token: challenge_token, code: codes.first }
      expect(response).to have_http_status(:ok)

      post "/api/v1/auth/otp/verify", params: { otp_token: challenge_token, code: codes.first }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "关闭两步验证后挑战票据失效" do
      enable_otp!(user)
      token = challenge_token
      user.disable_otp!

      post "/api/v1/auth/otp/verify", params: { otp_token: token, code: "000000" }

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /api/v1/profile/otp" do
    it "密码 + 动态码正确时关闭" do
      enable_otp!(user)

      delete "/api/v1/profile/otp",
             params: { password: "Password@123", code: current_code },
             headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(user.reload.otp_enabled?).to be false
      expect(user.otp_secret).to be_nil
    end

    it "密码错误时返回 422 且保持启用" do
      enable_otp!(user)

      delete "/api/v1/profile/otp",
             params: { password: "wrong-password", code: current_code },
             headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.otp_enabled?).to be true
    end
  end

  describe "POST /api/v1/profile/otp/recovery_codes" do
    it "重新生成后旧恢复码作废" do
      old_codes = enable_otp!(user)

      post "/api/v1/profile/otp/recovery_codes",
           params: { password: "Password@123", code: current_code },
           headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json_body["recovery_codes"].size).to eq(User::OTP_RECOVERY_CODE_COUNT)
      expect(user.reload.verify_recovery_code!(old_codes.first)).to be false
    end
  end

  describe "PATCH /api/v1/users/:id/otp/reset" do
    let(:super_admin) { create(:user, role_codes: [Role::SUPER_ADMIN_CODE]) }

    it "超级管理员可重置他人的两步验证并写审计日志" do
      enable_otp!(user)

      patch "/api/v1/users/#{user.id}/otp/reset", headers: auth_headers(super_admin)

      expect(response).to have_http_status(:ok)
      expect(user.reload.otp_enabled?).to be false
      expect(AdminAuditLog.last.action).to eq("reset_otp")
    end

    it "重置后给目标用户发安全通知并写入安全活动" do
      enable_otp!(user)

      expect do
        patch "/api/v1/users/#{user.id}/otp/reset", headers: auth_headers(super_admin)
      end.to have_enqueued_mail(UserMailer, :security_notice)

      event = user.security_events.recent.first
      expect(event.action).to eq("otp_disable")
      expect(event.detail).to eq("管理员重置")
    end

    it "无 system:user:update 权限时返回 403" do
      plain_user = create(:user)
      enable_otp!(user)

      patch "/api/v1/users/#{user.id}/otp/reset", headers: auth_headers(plain_user)

      expect(response).to have_http_status(:forbidden)
      expect(user.reload.otp_enabled?).to be true
    end

    it "不能重置自己的两步验证" do
      patch "/api/v1/users/#{super_admin.id}/otp/reset", headers: auth_headers(super_admin)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "高权限账号强制绑定两步验证" do
    let(:system_role) { create(:role, permission_codes: ["system:user:list"]) }
    let(:admin) { create(:user, email: "forced_otp@example.com", password: "Password@123") }

    before { admin.roles << system_role }

    # 强制策略用例要绕过 auth_headers 里的自动绑定，手工构造 token
    def raw_headers(target)
      session = session_for(target)
      token = JsonWebToken.encode_access(target.id, token_version: target.token_version, sid: session.sid)
      { "Authorization" => "Bearer #{token}" }
    end

    it "登录响应标记 otp_setup_required" do
      post "/api/v1/auth/login", params: { email: admin.email, password: "Password@123", client: "admin" }

      expect(response).to have_http_status(:ok)
      expect(json_body["access_token"]).to be_present
      expect(json_body["otp_setup_required"]).to be true
    end

    it "未绑定时业务接口返回 403，绑定相关接口放行" do
      get "/api/v1/users", headers: raw_headers(admin)

      expect(response).to have_http_status(:forbidden)
      expect(json_body["error"]).to include("两步验证")

      get "/api/v1/auth/me", headers: raw_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["otp_setup_required"]).to be true
    end

    it "未绑定时仍可查看登录设备并下线其他设备" do
      get "/api/v1/profile/sessions", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)

      get "/api/v1/profile/security_events", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)

      # 账号疑似被盗时，先止损（下线其他设备）再绑定两步验证
      delete "/api/v1/profile/sessions", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)
    end

    it "绑定完成后恢复正常访问" do
      admin.update_columns(otp_secret: ROTP::Base32.random, otp_enabled_at: Time.current)

      get "/api/v1/users", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(json_body["otp_setup_required"]).to be false
    end

    it "未完成强认证时仍可走 Passkey 绑定流程" do
      post "/api/v1/profile/passkeys/options", headers: raw_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["challenge_token"]).to be_present
    end

    it "绑定 Passkey 后同样视为满足强认证" do
      create(:webauthn_credential, user: admin)

      get "/api/v1/users", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: raw_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(json_body["otp_setup_required"]).to be false
    end

    it "超级管理员同样受约束" do
      super_admin = create(:user, role_codes: [Role::SUPER_ADMIN_CODE])

      get "/api/v1/users", headers: raw_headers(super_admin)

      expect(response).to have_http_status(:forbidden)
    end

    it "普通注册用户不受影响" do
      plain_user = create(:user)

      get "/api/v1/me/favorites", headers: raw_headers(plain_user)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "开发环境关闭两步验证总开关" do
    let(:system_role) { create(:role, permission_codes: ["system:user:list"]) }
    let(:admin) { create(:user, email: "dev_otp@example.com", password: "Password@123") }

    before do
      admin.roles << system_role
      allow(User).to receive(:otp_globally_enabled?).and_return(false)
    end

    # 绕过 auth_headers 的自动绑定，直接验证强制策略是否失效
    def raw_headers(target)
      session = session_for(target)
      token = JsonWebToken.encode_access(target.id, token_version: target.token_version, sid: session.sid)
      { "Authorization" => "Bearer #{token}" }
    end

    it "高权限账号不再被强制绑定，可直接访问业务接口" do
      get "/api/v1/users", headers: raw_headers(admin)

      expect(response).to have_http_status(:ok)
    end

    it "已启用两步验证的账号登录也不再要求动态码" do
      enable_otp!(admin)

      post "/api/v1/auth/login", params: { email: admin.email, password: "Password@123", client: "admin" }

      expect(response).to have_http_status(:ok)
      expect(json_body["otp_required"]).to be_nil
      expect(json_body["access_token"]).to be_present
    end

    it "关闭后不再接受两步验证票据" do
      enable_otp!(admin)
      otp_token = JsonWebToken.encode_otp(admin.id, token_version: admin.token_version)

      post "/api/v1/auth/otp/verify", params: { otp_token: otp_token, code: current_code(admin) }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
