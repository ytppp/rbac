require "rails_helper"

# 越权复核：普通用户（无任何后台权限）访问后台接口必须被拒绝，
# 未登录访问必须 401。新增后台接口时把路径补进下面的表里。
RSpec.describe "后台接口越权防护", type: :request do
  let(:user) { create(:user) }

  ADMIN_ENDPOINTS = [
    [ :get,    "/api/v1/admin/dashboard/stats" ],
    [ :get,    "/api/v1/admin/notes" ],
    [ :post,   "/api/v1/admin/notes" ],
    [ :get,    "/api/v1/admin/reviews" ],
    [ :get,    "/api/v1/admin/reviews/stats" ],
    [ :get,    "/api/v1/admin/reports" ],
    [ :patch,  "/api/v1/admin/reports/1" ],
    [ :get,    "/api/v1/admin/channels" ],
    [ :post,   "/api/v1/admin/channels" ],
    [ :get,    "/api/v1/admin/tags" ],
    [ :get,    "/api/v1/admin/sensitive_words" ],
    [ :post,   "/api/v1/admin/sensitive_words" ],
    [ :get,    "/api/v1/admin/announcements" ],
    [ :get,    "/api/v1/admin/audit_logs" ],
    [ :get,    "/api/v1/admin/exports/users" ],
    [ :get,    "/api/v1/admin/exports/notes" ],
    [ :get,    "/api/v1/users" ],
    [ :get,    "/api/v1/roles" ],
    [ :get,    "/api/v1/permissions" ],
    [ :get,    "/api/v1/login_logs" ]
  ].freeze

  describe "普通用户" do
    ADMIN_ENDPOINTS.each do |method, path|
      it "#{method.upcase} #{path} 返回 403" do
        process(method, path, headers: auth_headers(user), as: :json)

        expect(response).to have_http_status(:forbidden)
        expect(json_body["error"]).to include("无权限")
      end
    end
  end

  # 带 :id 的接口必须「先校验权限、再加载记录」：
  # 无权限时无论 id 是否存在都只能得到 403，否则可以靠 404 / 403 的差异探测数据是否存在
  ADMIN_ID_ENDPOINTS = [
    [ :get,    "/api/v1/admin/notes/0/reviews" ],
    [ :patch,  "/api/v1/admin/notes/0" ],
    [ :delete, "/api/v1/admin/notes/0" ],
    [ :post,   "/api/v1/admin/notes/0/submit" ],
    [ :post,   "/api/v1/admin/notes/0/withdraw" ],
    [ :patch,  "/api/v1/admin/notes/0/flags" ],
    [ :get,    "/api/v1/admin/reviews/0" ],
    [ :post,   "/api/v1/admin/reviews/0/approve" ],
    [ :post,   "/api/v1/admin/reviews/0/reject" ],
    [ :patch,  "/api/v1/admin/tags/0" ],
    [ :delete, "/api/v1/admin/tags/0" ],
    [ :get,    "/api/v1/roles/0" ],
    [ :patch,  "/api/v1/roles/0" ],
    [ :delete, "/api/v1/roles/0" ],
    [ :get,    "/api/v1/permissions/0" ],
    [ :patch,  "/api/v1/permissions/0" ],
    [ :delete, "/api/v1/permissions/0" ],
    [ :get,    "/api/v1/users/0" ],
    [ :get,    "/api/v1/users/0/profile" ],
    [ :patch,  "/api/v1/users/0" ],
    [ :delete, "/api/v1/users/0" ],
    [ :patch,  "/api/v1/users/0/status" ],
    [ :patch,  "/api/v1/users/0/ban" ],
    [ :patch,  "/api/v1/users/0/unban" ],
    [ :patch,  "/api/v1/users/0/mute" ],
    [ :patch,  "/api/v1/users/0/unmute" ],
    [ :patch,  "/api/v1/users/0/password" ],
    [ :patch,  "/api/v1/admin/channels/0" ],
    [ :patch,  "/api/v1/admin/channels/0/status" ],
    [ :patch,  "/api/v1/admin/sensitive_words/0" ],
    [ :delete, "/api/v1/admin/sensitive_words/0" ],
    [ :patch,  "/api/v1/admin/reports/0" ],
    [ :patch,  "/api/v1/login_logs/0/handle" ]
  ].freeze

  describe "普通用户访问不存在的 id" do
    ADMIN_ID_ENDPOINTS.each do |method, path|
      it "#{method.upcase} #{path} 返回 403 而不是 404" do
        process(method, path, headers: auth_headers(user), as: :json)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "普通用户操作已存在的记录" do
    it "POST /api/v1/admin/reviews/:id/approve 返回 403" do
      note = create(:note, status: :pending)

      post "/api/v1/admin/reviews/#{note.id}/approve", headers: auth_headers(user), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "DELETE /api/v1/admin/tags/:id 返回 403" do
      tag = Tag.create!(name: "越权测试标签")

      delete "/api/v1/admin/tags/#{tag.id}", headers: auth_headers(user), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "PATCH /api/v1/users/:id/ban 返回 403" do
      target = create(:user)

      patch "/api/v1/users/#{target.id}/ban",
            params: { reason: "测试" }, headers: auth_headers(user), as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "未登录" do
    it "GET /api/v1/admin/notes 返回 401" do
      get "/api/v1/admin/notes"

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
