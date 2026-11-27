require "rails_helper"

RSpec.describe "公告 / 站内信", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

  describe "发送全员公告" do
    it "给所有启用账号投递 system 通知，停用账号不投递" do
      enabled_user = create(:user, name: "启用用户")
      disabled_user = create(:user, name: "停用用户", status: :disabled)

      post "/api/v1/admin/announcements",
           params: { target: "all", title: "系统维护通知", body: "今晚 23 点维护" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:created)
      announcement = Announcement.last
      expect(announcement.target).to eq("all")
      expect(announcement.recipients_count).to eq(User.where(status: :enabled).count)

      notifications = Notification.where(action: "system", announcement_id: announcement.id)
      expect(notifications.count).to eq(announcement.recipients_count)
      expect(notifications.pluck(:user_id)).to include(enabled_user.id, admin.id)
      expect(notifications.pluck(:user_id)).not_to include(disabled_user.id)
      expect(notifications.first.title).to eq("系统维护通知")
      expect(notifications.first.body).to eq("今晚 23 点维护")

      expect(AdminAuditLog.last.target_type).to eq("Announcement")
    end
  end

  describe "发送给指定用户" do
    it "只给目标用户投递一条站内信" do
      receiver = create(:user, name: "指定用户")
      other = create(:user, name: "其他用户")

      post "/api/v1/admin/announcements",
           params: { target: "user", user_id: receiver.id, title: "私信标题", body: "私信内容" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:created)
      expect(json_body["target"]).to eq("user")

      expect(receiver.notifications.where(action: "system").count).to eq(1)
      expect(other.notifications.where(action: "system")).to be_empty
      expect(Notification.where(action: "system").count).to eq(1)
    end

    it "指定用户不存在时返回参数缺失" do
      post "/api/v1/admin/announcements",
           params: { target: "user", user_id: 0, title: "标题", body: "内容" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:bad_request)
      expect(Announcement.count).to eq(0)
    end
  end

  describe "用户搜索" do
    it "按昵称或邮箱搜索启用用户" do
      create(:user, name: "张三", email: "zhangsan@example.com")
      create(:user, name: "李四", email: "lisi@example.com")
      create(:user, name: "停用张三", email: "disabled@example.com", status: :disabled)

      get "/api/v1/admin/announcements/users", params: { keyword: "zhang" }, headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["email"] }).to eq([ "zhangsan@example.com" ])

      get "/api/v1/admin/announcements/users", params: { keyword: "张三" }, headers: auth_headers(admin)
      expect(json_body["items"].map { |item| item["name"] }).to eq([ "张三" ])
    end
  end

  describe "记录列表" do
    it "返回发送记录与目标用户信息" do
      receiver = create(:user, name: "接收人")
      Announcement.create!(title: "全员", body: "内容", target: :all, sender: admin, recipients_count: 3)
      Announcement.create!(title: "单发", body: "内容", target: :user, user: receiver, sender: admin, recipients_count: 1)

      get "/api/v1/admin/announcements", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["target"] }).to contain_exactly("all", "user")
      specific = json_body["items"].find { |item| item["target"] == "user" }
      expect(specific["user"]["name"]).to eq("接收人")
    end
  end

  describe "app 通知列表" do
    it "展示公告标题与正文" do
      receiver = create(:user, name: "接收人")
      announcement = Announcement.create!(title: "版本更新", body: "新增频道管理", target: :user, user: receiver, sender: admin)
      AnnouncementDelivery.call(announcement)

      get "/api/v1/notifications", headers: auth_headers(receiver)

      expect(response).to have_http_status(:ok)
      item = json_body["items"].first
      expect(item["action"]).to eq("system")
      expect(item["title"]).to eq("版本更新")
      expect(item["body"]).to eq("新增频道管理")
    end
  end

  describe "权限" do
    it "缺少 system:message:send 权限返回 403" do
      visitor = create(:user)
      visitor.roles << create(:role, code: "no_message", permission_codes: %w[dashboard])

      post "/api/v1/admin/announcements",
           params: { target: "all", title: "标题", body: "内容" },
           headers: auth_headers(visitor),
           as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end
end
