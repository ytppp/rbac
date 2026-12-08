require "rails_helper"

RSpec.describe "请求限流与撞库防护", type: :request do
  # 默认测试环境关闭 Rack::Attack，这里临时打开并换独立缓存，避免污染其他用例
  around do |example|
    Rack::Attack.enabled = true
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    Rack::Attack.enabled = false
  end

  describe "同一邮箱的登录尝试" do
    let!(:user) { create(:user, email: "limit_test@example.com", password: "Password@123") }

    it "超过每分钟 10 次后返回 429" do
      10.times do
        post "/api/v1/auth/login", params: { email: "limit_test@example.com", password: "wrong" }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end

      post "/api/v1/auth/login", params: { email: "limit_test@example.com", password: "wrong" }, as: :json

      expect(response).to have_http_status(:too_many_requests)
      expect(json_body["error"]).to include("频繁")
      expect(response.headers["Retry-After"]).to be_present
    end
  end

  describe "同一 IP 的撞库行为" do
    it "15 分钟内失败 20 次后直接拦截" do
      20.times do |index|
        post "/api/v1/auth/login", params: { email: "nobody#{index}@example.com", password: "wrong" }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end

      post "/api/v1/auth/login", params: { email: "nobody_final@example.com", password: "wrong" }, as: :json

      expect(response).to have_http_status(:forbidden)
      expect(json_body["error"]).to include("频繁")
    end
  end
end
