require "rails_helper"

RSpec.describe "Api::V1::Webauthn", type: :request do
  let(:user) { create(:user, email: "passkey_user@example.com", password: "Password@123") }

  # 真实签名由 webauthn gem 在服务端完成，这里只校验控制器编排：
  # 挑战票据、凭证落库、登录态签发与失败日志。
  def stub_registration_credential(id: "new-credential-id", public_key: "new-public-key", sign_count: 0)
    credential = instance_double(
      WebAuthn::PublicKeyCredentialWithAttestation,
      verify: true,
      id: id,
      public_key: public_key,
      sign_count: sign_count
    )
    allow(WebAuthn::Credential).to receive(:from_create).and_return(credential)
  end

  def stub_authentication_credential(id:, sign_count: 1)
    credential = instance_double(
      WebAuthn::PublicKeyCredentialWithAssertion,
      verify: true,
      id: id,
      sign_count: sign_count
    )
    allow(WebAuthn::Credential).to receive(:from_get).and_return(credential)
  end

  def registration_token
    post "/api/v1/profile/passkeys/options", headers: auth_headers(user)
    json_body["challenge_token"]
  end

  describe "POST /api/v1/profile/passkeys/options" do
    it "返回挑战与挑战票据" do
      post "/api/v1/profile/passkeys/options", headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json_body["options"]["challenge"]).to be_present
      expect(json_body["options"]["user"]["name"]).to eq(user.email)
      expect(json_body["challenge_token"]).to be_present
    end

    it "未登录时返回 401" do
      post "/api/v1/profile/passkeys/options"

      expect(response).to have_http_status(:unauthorized)
    end

    it "达到绑定上限时拒绝继续绑定" do
      create_list(:webauthn_credential, Api::V1::WebauthnController::MAX_CREDENTIALS, user: user)

      post "/api/v1/profile/passkeys/options", headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "POST /api/v1/profile/passkeys" do
    it "挑战有效时绑定成功并保存公钥" do
      stub_registration_credential

      post "/api/v1/profile/passkeys",
           params: { credential: { id: "ignored" }, challenge_token: registration_token, nickname: "我的笔记本" },
           headers: auth_headers(user)

      expect(response).to have_http_status(:created)
      expect(json_body["nickname"]).to eq("我的笔记本")
      record = user.webauthn_credentials.sole
      expect(record.external_id).to eq("new-credential-id")
      expect(record.public_key).to eq("new-public-key")
    end

    it "挑战票据缺失时返回 422" do
      stub_registration_credential

      post "/api/v1/profile/passkeys",
           params: { credential: { id: "ignored" }, challenge_token: "invalid-token" },
           headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.webauthn_credentials).to be_empty
    end

    it "验签失败时返回 422 且不落库" do
      credential = instance_double(WebAuthn::PublicKeyCredentialWithAttestation)
      allow(credential).to receive(:verify).and_raise(WebAuthn::VerificationError)
      allow(WebAuthn::Credential).to receive(:from_create).and_return(credential)

      post "/api/v1/profile/passkeys",
           params: { credential: { id: "ignored" }, challenge_token: registration_token },
           headers: auth_headers(user)

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.webauthn_credentials).to be_empty
    end
  end

  describe "GET / DELETE /api/v1/profile/passkeys" do
    it "只列出自己的 Passkey，解绑也只影响自己" do
      mine = create(:webauthn_credential, user: user, nickname: "我的手机")
      others = create(:webauthn_credential)

      get "/api/v1/profile/passkeys", headers: auth_headers(user)
      expect(json_body["items"].map { |item| item["id"] }).to eq([mine.id])

      delete "/api/v1/profile/passkeys/#{others.id}", headers: auth_headers(user)
      expect(response).to have_http_status(:not_found)

      delete "/api/v1/profile/passkeys/#{mine.id}", headers: auth_headers(user)
      expect(response).to have_http_status(:ok)
      expect(user.webauthn_credentials).to be_empty
    end
  end

  describe "POST /api/v1/auth/passkey/options" do
    it "账号未绑定 Passkey 时提示改用密码登录" do
      post "/api/v1/auth/passkey/options", params: { email: user.email }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "已绑定时下发只包含该账号凭证的挑战" do
      record = create(:webauthn_credential, user: user)

      post "/api/v1/auth/passkey/options", params: { email: user.email }

      expect(response).to have_http_status(:ok)
      expect(json_body["options"]["allowCredentials"].first["id"]).to eq(record.external_id)
      expect(json_body["challenge_token"]).to be_present
    end
  end

  describe "POST /api/v1/auth/passkey/verify" do
    let!(:record) { create(:webauthn_credential, user: user, external_id: "existing-credential", sign_count: 1) }

    def login_token
      post "/api/v1/auth/passkey/options", params: { email: user.email }
      json_body["challenge_token"]
    end

    it "验签通过后签发 token 并更新签名计数器" do
      stub_authentication_credential(id: "existing-credential", sign_count: 5)

      post "/api/v1/auth/passkey/verify",
           params: { credential: { id: "existing-credential" }, challenge_token: login_token }

      expect(response).to have_http_status(:ok)
      expect(json_body["access_token"]).to be_present
      expect(record.reload.sign_count).to eq(5)
      expect(record.last_used_at).to be_present
      expect(LoginLog.where(user: user, success: true)).to exist
    end

    it "凭证已解绑时返回 422 并记录失败日志" do
      stub_authentication_credential(id: "unknown-credential")

      post "/api/v1/auth/passkey/verify",
           params: { credential: { id: "unknown-credential" }, challenge_token: login_token }

      expect(response).to have_http_status(:unprocessable_content)
      log = LoginLog.where(user: user, success: false).recent.first
      expect(log.failure_reason).to eq("Passkey 校验失败")
    end

    it "挑战票据无效时返回 422" do
      post "/api/v1/auth/passkey/verify",
           params: { credential: { id: "existing-credential" }, challenge_token: "tampered" }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
