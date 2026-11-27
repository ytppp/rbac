require "rails_helper"

RSpec.describe "后台操作审计日志", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let!(:target) { create(:user, name: "原始昵称") }

  describe "写入" do
    it "编辑用户时记录 before / after" do
      patch "/api/v1/users/#{target.id}", params: { name: "新昵称" }, headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)

      log = AdminAuditLog.last
      expect(log.action).to eq("update")
      expect(log.target_type).to eq("User")
      expect(log.target_id).to eq(target.id)
      expect(log.target_label).to eq(target.email)
      expect(log.changeset.dig("before", "name")).to eq("原始昵称")
      expect(log.changeset.dig("after", "name")).to eq("新昵称")
      expect(log.user).to eq(admin)
    end

    it "重置密码日志不落密码字段" do
      patch "/api/v1/users/#{target.id}/password",
            params: { password: "NewPass@123", password_confirmation: "NewPass@123" },
            headers: auth_headers(admin),
            as: :json

      log = AdminAuditLog.find_by(action: "reset_password")
      expect(log).to be_present
      expect(log.changeset.to_s).not_to include("NewPass@123")
    end
  end

  describe "查询" do
    before do
      AdminAuditLog.create!(user: admin, action: "delete", target_type: "User", target_label: "del@example.com")
      AdminAuditLog.create!(user: admin, action: "create", target_type: "User", target_label: "new@example.com")
    end

    it "按动作筛选并返回筛选项" do
      get "/api/v1/admin/audit_logs", params: { action_type: "delete" }, headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].length).to eq(1)
      expect(json_body["items"].first["action"]).to eq("delete")
      expect(json_body["filters"]["actions"]).to be_present
      expect(json_body["meta"]["total"]).to eq(1)
    end

    it "按关键字搜索对象标识" do
      get "/api/v1/admin/audit_logs", params: { keyword: "new@" }, headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["target_label"] }).to contain_exactly("new@example.com")
    end

    it "缺少 system:audit:list 权限返回 403" do
      visitor = create(:user, role_codes: [])
      visitor.roles << create(:role, code: "no_audit", permission_codes: %w[dashboard])

      get "/api/v1/admin/audit_logs", headers: auth_headers(visitor)

      expect(response).to have_http_status(:forbidden)
    end
  end
end
