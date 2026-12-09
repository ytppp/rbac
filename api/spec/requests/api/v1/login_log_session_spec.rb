require "rails_helper"

RSpec.describe "登录日志关联设备会话", type: :request do
  let(:operator) do
    account = create(:user)
    account.roles << create(:role, permission_codes: ["system:login_log:list"])
    account
  end
  let(:user) { create(:user, email: "sid_target@example.com", password: "Password@123") }

  it "登录成功后在日志里记录 sid，并指向真实会话" do
    post "/api/v1/auth/login", params: { email: user.email, password: "Password@123" }

    log = LoginLog.successful.where(user_id: user.id).recent.first
    expect(log.sid).to be_present
    expect(user.user_sessions.find_by(sid: log.sid)).to be_present
  end

  it "后台可按日志下线对应设备，该设备 token 立即失效" do
    post "/api/v1/auth/login", params: { email: user.email, password: "Password@123" }
    token = json_body["access_token"]
    log = LoginLog.successful.where(user_id: user.id).recent.first

    delete "/api/v1/login_logs/#{log.id}/session", headers: auth_headers(operator)

    expect(response).to have_http_status(:ok)
    expect(json_body["session_active"]).to be false
    expect(user.user_sessions.find_by(sid: log.sid).revoked_at).to be_present
    expect(AdminAuditLog.last.action).to eq("revoke_session")

    get "/api/v1/profile", headers: { "Authorization" => "Bearer #{token}" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "没有关联会话的日志无法下线设备" do
    log = LoginLog.record_success(user: user, email: user.email, ip: "127.0.0.1", user_agent: "RSpec")

    delete "/api/v1/login_logs/#{log.id}/session", headers: auth_headers(operator)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "无 system:login_log:list 权限时返回 403" do
    log = LoginLog.record_success(user: user, email: user.email, ip: "127.0.0.1", user_agent: "RSpec")

    delete "/api/v1/login_logs/#{log.id}/session", headers: auth_headers(create(:user))

    expect(response).to have_http_status(:forbidden)
  end
end
