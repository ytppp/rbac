require "rails_helper"

# 两步验证现在由 Passkey 承担：绑定即开启，解绑全部设备即关闭。
# 这里覆盖强制绑定策略、管理员重置与总开关，登录挑战链路见 webauthn_spec。
RSpec.describe "两步验证（Passkey）", type: :request do
  let(:user) { create(:user, email: "two_factor_user@example.com", password: "Password@123") }

  # 强制策略用例要绕过 auth_headers 里的自动绑定，手工构造 token
  def raw_headers(target)
    session = session_for(target)
    token = JsonWebToken.encode_access(target.id, token_version: target.token_version, sid: session.sid)
    { "Authorization" => "Bearer #{token}" }
  end

  describe "管理员重置他人的两步验证" do
    let(:super_admin) { create(:user, role_codes: [Role::SUPER_ADMIN_CODE]) }

    it "解绑全部 Passkey 并写审计日志" do
      create_list(:webauthn_credential, 2, user: user)

      patch "/api/v1/users/#{user.id}/passkeys/reset", headers: auth_headers(super_admin)

      expect(response).to have_http_status(:ok)
      expect(user.webauthn_credentials).to be_empty
      expect(AdminAuditLog.last.action).to eq("reset_passkeys")
    end

    it "重置后给目标用户发安全通知并写入安全活动" do
      create(:webauthn_credential, user: user)

      expect do
        patch "/api/v1/users/#{user.id}/passkeys/reset", headers: auth_headers(super_admin)
      end.to have_enqueued_mail(UserMailer, :security_notice)

      event = user.security_events.recent.first
      expect(event.action).to eq("otp_disable")
      expect(event.detail).to eq("管理员重置")
    end

    it "无 system:user:update 权限时返回 403" do
      plain_user = create(:user)
      create(:webauthn_credential, user: user)

      patch "/api/v1/users/#{user.id}/passkeys/reset", headers: auth_headers(plain_user)

      expect(response).to have_http_status(:forbidden)
      expect(user.webauthn_credentials).to exist
    end

    it "不能重置自己的两步验证" do
      patch "/api/v1/users/#{super_admin.id}/passkeys/reset", headers: auth_headers(super_admin)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "高权限账号强制绑定两步验证" do
    let(:system_role) { create(:role, permission_codes: ["system:user:list"]) }
    let(:admin) { create(:user, email: "forced_2fa@example.com", password: "Password@123") }

    before do
      admin.roles << system_role
      allow(User).to receive(:two_factor_globally_enabled?).and_return(true)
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
      expect(json_body["error"]).to include("Passkey")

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

    it "未完成强认证时仍可走 Passkey 绑定流程" do
      post "/api/v1/profile/passkeys/options", headers: raw_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["challenge_token"]).to be_present
    end

    it "绑定 Passkey 后恢复正常访问" do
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
    let(:admin) { create(:user, email: "dev_2fa@example.com", password: "Password@123") }

    before do
      admin.roles << system_role
      allow(User).to receive(:two_factor_globally_enabled?).and_return(false)
    end

    it "高权限账号不再被强制绑定，可直接访问业务接口" do
      get "/api/v1/users", headers: raw_headers(admin)

      expect(response).to have_http_status(:ok)
    end

    it "已绑定 Passkey 的账号登录也不再要求二次验证" do
      create(:webauthn_credential, user: admin)

      post "/api/v1/auth/login", params: { email: admin.email, password: "Password@123", client: "admin" }

      expect(response).to have_http_status(:ok)
      expect(json_body["otp_required"]).to be_nil
      expect(json_body["access_token"]).to be_present
    end

    it "关闭后不再接受两步验证票据" do
      create(:webauthn_credential, user: admin)
      otp_token = JsonWebToken.encode_otp(admin.id, token_version: admin.token_version)

      post "/api/v1/auth/passkey/options", params: { otp_token: otp_token }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
