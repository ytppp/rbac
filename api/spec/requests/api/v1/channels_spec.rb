require "rails_helper"

RSpec.describe "频道管理", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

  describe "公开频道列表" do
    it "只返回启用中的频道，并按 sort 排序" do
      create(:channel, name: "穿搭", icon: "👗", sort: 2)
      create(:channel, name: "美食", icon: "🍜", sort: 1)
      create(:channel, name: "已下线频道", sort: 0, status: :disabled)

      get "/api/v1/channels"

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["name"] }).to eq(%w[美食 穿搭])
      expect(json_body["items"].first["icon"]).to eq("🍜")
    end
  end

  describe "后台维护" do
    it "列表返回内容数量，按排序返回" do
      create(:channel, name: "穿搭", sort: 2)
      create(:channel, name: "美食", sort: 1)
      create(:note, channel: "穿搭")
      create(:note, channel: "美食")

      get "/api/v1/admin/channels", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      names = json_body["items"].map { |item| item["name"] }
      expect(names).to eq(%w[美食 穿搭])
      expect(json_body["items"].first["notes_count"]).to eq(1)
    end

    it "新建频道" do
      post "/api/v1/admin/channels",
           params: { name: "露营", icon: "⛺", sort: 3 },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:created)
      expect(json_body["name"]).to eq("露营")
      expect(Channel.find_by(name: "露营").icon).to eq("⛺")
      expect(AdminAuditLog.last.action).to eq("create")
      expect(AdminAuditLog.last.target_type).to eq("Channel")
    end

    it "改名后同步已有内容的频道展示名" do
      note = create(:note, channel: "旅行")
      channel = Channel.find_by!(name: "旅行")

      patch "/api/v1/admin/channels/#{channel.id}",
            params: { name: "出行" },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(json_body["name"]).to eq("出行")
      expect(note.reload.channel).to eq("出行")
      expect(AdminAuditLog.last.changeset.dig("before", "name")).to eq("旅行")
      expect(AdminAuditLog.last.changeset.dig("after", "name")).to eq("出行")
    end

    it "下线频道后，该频道内容从 app 消失" do
      note = create(:note, channel: "旅行")
      channel = Channel.find_by!(name: "旅行")

      patch "/api/v1/admin/channels/#{channel.id}/status",
            params: { status: "disabled" },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(channel.reload).to be_disabled

      get "/api/v1/notes"
      expect(json_body["items"]).to be_empty

      get "/api/v1/notes/#{note.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "缺少 content:channel:list 权限返回 403" do
      visitor = create(:user)
      visitor.roles << create(:role, code: "no_channel", permission_codes: %w[dashboard])

      get "/api/v1/admin/channels", headers: auth_headers(visitor)

      expect(response).to have_http_status(:forbidden)
    end
  end
end
