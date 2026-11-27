require "rails_helper"

RSpec.describe "敏感词过滤", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let!(:sensitive_word) { SensitiveWord.create!(word: "违禁词", created_by: admin.id) }

  describe "词库维护" do
    it "新增、改词、删除并写审计日志" do
      post "/api/v1/admin/sensitive_words",
           params: { word: "广告" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:created)
      word = SensitiveWord.find_by!(word: "广告")
      expect(AdminAuditLog.last.target_type).to eq("SensitiveWord")

      patch "/api/v1/admin/sensitive_words/#{word.id}",
            params: { enabled: false },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(word.reload.enabled).to be(false)

      delete "/api/v1/admin/sensitive_words/#{word.id}", headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(SensitiveWord.exists?(word.id)).to be(false)
      expect(AdminAuditLog.last.action).to eq("delete")
    end

    it "缺少权限返回 403" do
      visitor = create(:user)
      visitor.roles << create(:role, code: "no_word", permission_codes: %w[dashboard])

      get "/api/v1/admin/sensitive_words", headers: auth_headers(visitor)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "内容过滤" do
    it "后台新建内容时过滤标题、正文与分段" do
      post "/api/v1/admin/notes",
           params: {
             title: "这是违禁词的标题",
             content: "正文里有违禁词",
             channel: "穿搭",
             cover_url: "https://example.com/cover.jpg",
             cover_ratio: 0.75,
             avatar_color: "#ff6b6b",
             sections: [ { type: "text", title: "违禁词小标题", content: "违禁词内容" } ]
           },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:created)
      note = Note.last
      expect(note.title).to eq("这是***的标题")
      expect(note.content).to eq("正文里有***")
      expect(note.sections.first["title"]).to eq("***小标题")
      expect(note.sections.first["content"]).to eq("***内容")
    end

    it "过滤评论内容" do
      user = create(:user)
      note = create(:note, title: "内容")

      post "/api/v1/notes/#{note.id}/comments",
           params: { content: "这里有违禁词" },
           headers: auth_headers(user),
           as: :json

      expect(response).to have_http_status(:created)
      expect(Comment.last.content).to eq("这里有***")
    end

    it "停用词条后不再过滤" do
      sensitive_word.update!(enabled: false)
      user = create(:user)
      note = create(:note, title: "内容")

      post "/api/v1/notes/#{note.id}/comments",
           params: { content: "这里有违禁词" },
           headers: auth_headers(user),
           as: :json

      expect(Comment.last.content).to eq("这里有违禁词")
    end
  end
end
