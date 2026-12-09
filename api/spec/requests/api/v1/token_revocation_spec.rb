require "rails_helper"

# JWT 即时吊销：改密 / 封禁后，已签发的 access / refresh token 立即失效
RSpec.describe "Token 吊销", type: :request do
  let(:user) { create(:user, password: "Password@123") }

  describe "修改密码" do
    it "旧 access token 立即失效" do
      old_headers = auth_headers(user)

      patch "/api/v1/profile/password",
            params: {
              current_password: "Password@123",
              password: "NewPass@123",
              password_confirmation: "NewPass@123"
            },
            headers: old_headers,
            as: :json

      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: old_headers
      expect(response).to have_http_status(:unauthorized)
    end

    it "旧 refresh token 不能续期" do
      refresh_token = JsonWebToken.encode_refresh(user.id, token_version: user.token_version, sid: session_for(user).sid)

      patch "/api/v1/profile/password",
            params: {
              current_password: "Password@123",
              password: "NewPass@123",
              password_confirmation: "NewPass@123"
            },
            headers: auth_headers(user),
            as: :json
      expect(response).to have_http_status(:ok)

      post "/api/v1/auth/refresh", params: { refresh_token: refresh_token }, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "封禁" do
    let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

    it "封禁后旧 token 失效，解封也不会恢复" do
      old_headers = auth_headers(user)

      patch "/api/v1/users/#{user.id}/ban",
            params: { reason: "违规内容", duration_days: 1 },
            headers: auth_headers(admin),
            as: :json
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: old_headers
      expect(response).to have_http_status(:unauthorized)

      patch "/api/v1/users/#{user.id}/unban", headers: auth_headers(admin), as: :json
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: old_headers
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
