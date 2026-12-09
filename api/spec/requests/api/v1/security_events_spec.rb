require "rails_helper"

RSpec.describe "Api::V1::SecurityEvents", type: :request do
  let(:user) { create(:user, email: "sec_event@example.com", password: "Password@123") }

  describe "GET /api/v1/profile/security_events" do
    it "按时间倒序返回本人的安全活动" do
      SecurityEvent.record!(user: user, action: "login", detail_code: "password_login", ip: "10.0.0.1")
      SecurityEvent.record!(user: user, action: "password_change", ip: "10.0.0.2")

      get "/api/v1/profile/security_events", headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      items = json_body["items"]
      expect(items.map { |item| item["action"] }).to eq(%w[password_change login])
      expect(items.first["label"]).to eq("修改密码")
      # 标准动作带上 detail_code，前端据此做多语言渲染
      expect(items.last["detail_code"]).to eq("password_login")
    end

    it "支持分页并返回 meta" do
      25.times { SecurityEvent.record!(user: user, action: "login", detail_code: "password_login") }

      get "/api/v1/profile/security_events", params: { page: 2, per_page: 10 }, headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].size).to eq(10)
      expect(json_body.dig("meta", "page")).to eq(2)
      expect(json_body.dig("meta", "total")).to eq(25)
      expect(json_body.dig("meta", "total_pages")).to eq(3)
    end

    it "不返回其他用户的活动" do
      create(:security_event, user: create(:user))

      get "/api/v1/profile/security_events", headers: auth_headers(user)

      expect(json_body["items"]).to be_empty
    end

    it "未登录时返回 401" do
      get "/api/v1/profile/security_events"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "自动记录" do
    it "登录成功后写入一条登录活动" do
      post "/api/v1/auth/login", params: { email: user.email, password: "Password@123" }

      event = user.security_events.recent.first
      expect(event.action).to eq("login")
      expect(event.detail_code).to eq("password_login")
      expect(event.detail).to eq("密码登录")
    end

    it "修改密码后写入活动" do
      patch "/api/v1/profile/password",
            params: {
              current_password: "Password@123",
              password: "NewPass@123",
              password_confirmation: "NewPass@123"
            },
            headers: auth_headers(user),
            as: :json

      expect(user.security_events.recent.first.action).to eq("password_change")
    end
  end
end
