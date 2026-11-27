require "rails_helper"

RSpec.describe "内容运营标记（推荐 / 置顶 / 加精）", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

  describe "设置标记" do
    it "可以置顶、推荐、加精并写审计日志" do
      note = create(:note, title: "待运营内容")

      patch "/api/v1/admin/notes/#{note.id}/flags",
            params: { pinned: true, recommended: true, featured: true },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(json_body["pinned"]).to be(true)
      expect(json_body["recommended"]).to be(true)
      expect(json_body["featured"]).to be(true)

      log = AdminAuditLog.last
      expect(log.action).to eq("flag")
      expect(log.target_type).to eq("Note")
      expect(log.changeset.dig("after", "pinned")).to be(true)
    end

    it "未传任何标记返回参数缺失" do
      note = create(:note, title: "无标记")

      patch "/api/v1/admin/notes/#{note.id}/flags",
            params: {},
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:bad_request)
    end

    it "普通用户没有 content:note:feature 权限返回 403" do
      note = create(:note, title: "别人的内容")
      author = create(:user)
      author.roles << create(:role, code: "no_feature", permission_codes: %w[content:note:list content:note:update])

      patch "/api/v1/admin/notes/#{note.id}/flags",
            params: { pinned: true },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "app 首页排序" do
    it "置顶 > 推荐 > 普通排序" do
      plain = create(:note, title: "普通A", sort: 1)
      recommended = create(:note, title: "推荐B", sort: 2)
      pinned = create(:note, title: "置顶C", sort: 3)

      recommended.update!(recommended: true)
      pinned.update!(pinned: true)

      get "/api/v1/notes"

      expect(json_body["items"].map { |item| item["title"] }).to eq([ "置顶C", "推荐B", "普通A" ])
      expect(json_body["items"].first).to include("pinned" => true, "recommended" => false)
      expect(plain.reload.pinned).to be(false)
    end
  end
end
