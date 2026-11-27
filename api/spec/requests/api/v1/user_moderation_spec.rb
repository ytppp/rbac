require "rails_helper"

RSpec.describe "用户详情 / 封禁禁言 / 登录日志", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let(:target) { create(:user, name: "被管理用户") }

  describe "用户详情" do
    it "返回发布内容、评论、被举报与登录记录" do
      note = create(:note, user: target, status: :published, title: "用户发布的内容")
      comment = create(:comment, user: target, note: note, content: "用户评论")
      reporter = create(:user, name: "举报人")
      create(:report, note: note, user: reporter)
      create(:report, :comment, comment: comment, user: reporter)
      LoginLog.create!(user: target, email: target.email, ip: "1.1.1.1", success: true, abnormal: true,
                       abnormal_reason: "首次使用该 IP 登录")

      get "/api/v1/users/#{target.id}/profile", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["stats"]["notes_count"]).to eq(1)
      expect(json_body["stats"]["comments_count"]).to eq(1)
      expect(json_body["stats"]["reports_count"]).to eq(2)
      expect(json_body["stats"]["abnormal_login_count"]).to eq(1)
      expect(json_body["notes"].first["title"]).to eq("用户发布的内容")
      expect(json_body["comments"].first["content"]).to eq("用户评论")
      expect(json_body["reports"].length).to eq(2)
    end
  end

  describe "封禁 / 禁言" do
    it "封禁写入原因和到期时间，并发站内信" do
      patch "/api/v1/users/#{target.id}/ban",
            params: { reason: "恶意刷屏", duration_days: 7 },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      target.reload
      expect(target.status).to eq("disabled")
      expect(target.ban_reason).to eq("恶意刷屏")
      expect(target.banned_until).to be_present
      expect(target.notifications.where(action: "system").count).to eq(1)
    end

    it "封禁到期后自动解禁" do
      target.update!(status: :disabled, ban_reason: "临时封禁", banned_until: 1.minute.from_now)
      target.update_columns(banned_until: 1.minute.ago)

      UserBanExpiryJob.perform_now(target.id)

      expect(target.reload.status).to eq("enabled")
      expect(target.ban_reason).to be_nil
      expect(target.banned_until).to be_nil
    end

    it "禁言期间不能评论，解除后恢复" do
      note = create(:note, status: :published)
      target.update!(mute_reason: "引战", muted_until: 1.day.from_now)

      post "/api/v1/notes/#{note.id}/comments",
           params: { content: "测试评论" },
           headers: auth_headers(target),
           as: :json

      expect(response).to have_http_status(:forbidden)
      expect(Comment.where(user_id: target.id).count).to eq(0)

      patch "/api/v1/users/#{target.id}/unmute", headers: auth_headers(admin), as: :json

      post "/api/v1/notes/#{note.id}/comments",
           params: { content: "解除后评论" },
           headers: auth_headers(target),
           as: :json

      expect(response).to have_http_status(:created)
    end
  end

  describe "登录日志" do
    it "登录成功写入日志" do
      post "/api/v1/auth/login",
           params: { email: target.email, password: "Password@123" },
           as: :json

      expect(response).to have_http_status(:ok)
      log = LoginLog.where(user_id: target.id).recent.first
      expect(log.success).to be(true)
    end

    it "密码错误写入失败日志" do
      post "/api/v1/auth/login",
           params: { email: target.email, password: "wrong-password" },
           as: :json

      expect(response).to have_http_status(:unauthorized)
      log = LoginLog.where(email: target.email).recent.first
      expect(log.success).to be(false)
      expect(log.failure_reason).to eq("密码错误")
    end

    it "后台可以查询异常登录" do
      LoginLog.create!(user: target, email: target.email, ip: "2.2.2.2", success: true,
                       abnormal: true, abnormal_reason: "首次使用该设备登录")

      get "/api/v1/login_logs", params: { abnormal: true }, headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].length).to eq(1)
      expect(json_body["items"].first["abnormal_reason"]).to eq("首次使用该设备登录")
      expect(json_body["summary"]["abnormal"]).to eq(1)
    end
  end
end
