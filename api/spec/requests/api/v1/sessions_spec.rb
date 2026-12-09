require "rails_helper"

RSpec.describe "Api::V1::Sessions", type: :request do
  let(:user) { create(:user, email: "session_user@example.com", password: "Password@123") }

  # 走真实登录拿一对带 sid 的 token，避免手工造会话
  def login!(email = user.email, password: "Password@123")
    post "/api/v1/auth/login", params: { email: email, password: password }
    json_body
  end

  def bearer(token)
    { "Authorization" => "Bearer #{token}" }
  end

  describe "GET /api/v1/profile/sessions" do
    it "返回在线设备并标记当前设备" do
      body = login!
      other = create(:user_session, user: user, ip: "10.0.0.8", user_agent: "另一台设备")

      get "/api/v1/profile/sessions", headers: bearer(body["access_token"])

      expect(response).to have_http_status(:ok)
      items = json_body["items"]
      expect(items.size).to eq(2)
      expect(items.count { |item| item["current"] }).to eq(1)
      expect(items.map { |item| item["id"] }).to include(other.id)
    end

    it "不展示已下线的设备" do
      body = login!
      create(:user_session, user: user, revoked_at: Time.current)

      get "/api/v1/profile/sessions", headers: bearer(body["access_token"])

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].size).to eq(1)
    end

    it "未登录时返回 401" do
      get "/api/v1/profile/sessions"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /api/v1/profile/sessions/:id" do
    it "下线指定设备后该设备的 token 立即失效" do
      body = login!
      other = create(:user_session, user: user)
      other_token = JsonWebToken.encode_access(user.id, token_version: user.token_version, sid: other.sid)

      delete "/api/v1/profile/sessions/#{other.id}", headers: bearer(body["access_token"])
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: bearer(other_token)
      expect(response).to have_http_status(:unauthorized)
    end

    it "当前设备不能通过下线接口误伤自己" do
      body = login!
      current = user.user_sessions.sole

      delete "/api/v1/profile/sessions/#{current.id}", headers: bearer(body["access_token"])

      expect(response).to have_http_status(:unprocessable_content)
      get "/api/v1/auth/me", headers: bearer(body["access_token"])
      expect(response).to have_http_status(:ok)
    end

    it "不能下线其他用户的会话" do
      body = login!
      stranger = create(:user_session)

      delete "/api/v1/profile/sessions/#{stranger.id}", headers: bearer(body["access_token"])

      expect(response).to have_http_status(:not_found)
      expect(stranger.reload.revoked_at).to be_nil
    end
  end

  describe "DELETE /api/v1/profile/sessions" do
    it "下线除当前设备外的全部会话" do
      body = login!
      others = create_list(:user_session, 2, user: user)

      delete "/api/v1/profile/sessions", headers: bearer(body["access_token"])

      expect(response).to have_http_status(:ok)
      expect(json_body["count"]).to eq(2)
      expect(others.map { |session| session.reload.revoked_at }).to all(be_present)

      # 当前设备不受影响
      get "/api/v1/auth/me", headers: bearer(body["access_token"])
      expect(response).to have_http_status(:ok)
    end
  end

  describe "会话被下线后的续期" do
    it "已下线会话的 refresh token 不能续期" do
      body = login!
      user.user_sessions.find_each(&:revoke!)

      post "/api/v1/auth/refresh", params: { refresh_token: body["refresh_token"] }

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "登出" do
    it "登出后当前 token 立即失效" do
      body = login!

      delete "/api/v1/auth/logout", headers: bearer(body["access_token"])
      expect(response).to have_http_status(:ok)

      get "/api/v1/auth/me", headers: bearer(body["access_token"])
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
