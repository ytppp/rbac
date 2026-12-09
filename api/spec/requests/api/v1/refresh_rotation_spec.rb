require "rails_helper"

RSpec.describe "登录续期轮换", type: :request do
  let(:user) { create(:user) }

  def login!
    post "/api/v1/auth/login", params: { email: user.email, password: "Password@123" }
    expect(response).to have_http_status(:ok)
    json_body
  end

  it "每次续期换新 refresh token，新票据可以继续续期" do
    first = login!.fetch("refresh_token")

    post "/api/v1/auth/refresh", params: { refresh_token: first }
    expect(response).to have_http_status(:ok)
    second = json_body.fetch("refresh_token")
    expect(second).not_to eq(first)

    post "/api/v1/auth/refresh", params: { refresh_token: second }
    expect(response).to have_http_status(:ok)
  end

  it "旧 refresh token 重放时拒绝并下线该设备" do
    first = login!.fetch("refresh_token")

    post "/api/v1/auth/refresh", params: { refresh_token: first }
    expect(response).to have_http_status(:ok)

    # 同一张旧票据再次出现：按凭证泄露处理
    post "/api/v1/auth/refresh", params: { refresh_token: first }
    expect(response).to have_http_status(:unauthorized)

    expect(user.user_sessions.active.count).to eq(0)
  end

  it "下线后的会话无法续期" do
    payload = login!
    user.user_sessions.active.update_all(revoked_at: Time.current)

    post "/api/v1/auth/refresh", params: { refresh_token: payload.fetch("refresh_token") }
    expect(response).to have_http_status(:unauthorized)
  end
end
