require "rails_helper"

RSpec.describe "运营工具：批量内容 / CSV 导出 / 素材库", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

  describe "POST /api/v1/admin/notes/batch" do
    it "批量下架并写审核流水" do
      notes = create_list(:note, 2, status: :published)

      post "/api/v1/admin/notes/batch",
           params: { ids: notes.map(&:id), operation: "archive" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:ok)
      expect(json_body["processed"]).to eq(2)
      expect(notes.map { |note| note.reload.status }).to all(eq("archived"))
      expect(NoteReview.where(note: notes, action: "archive").count).to eq(2)
    end

    it "批量修改频道" do
      notes = create_list(:note, 2, status: :published, channel: "旧频道")

      post "/api/v1/admin/notes/batch",
           params: { ids: notes.map(&:id), operation: "channel", channel: "新频道" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:ok)
      expect(notes.map { |note| note.reload.channel }).to all(eq("新频道"))
    end

    it "批量删除" do
      notes = create_list(:note, 2, status: :draft)

      post "/api/v1/admin/notes/batch",
           params: { ids: notes.map(&:id), operation: "delete" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:ok)
      expect(Note.where(id: notes.map(&:id))).not_to exist
    end

    it "不支持的批量操作返回 403" do
      note = create(:note, status: :draft)

      post "/api/v1/admin/notes/batch",
           params: { ids: [ note.id ], operation: "unknown" },
           headers: auth_headers(admin),
           as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "GET /api/v1/admin/dashboard/stats" do
    it "返回内容状态、审核健康度、频道分布与 14 天趋势" do
      create(:note, status: :published, channel: "穿搭")

      get "/api/v1/admin/dashboard/stats", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json_body["content_status"]).to include("published", "pending", "rejected")
      expect(json_body["review"]).to include("avg_pending_hours", "overdue", "today")
      expect(json_body["reports"]).to include("pending", "resolved", "ignored")
      expect(json_body["channels"].first).to include("name" => "穿搭")
      expect(json_body["trend"].length).to eq(14)
      expect(json_body["trend"].first).to include("reviewed")
    end
  end

  describe "CSV 导出" do
    it "导出用户 CSV，带 UTF-8 BOM 与中文表头" do
      create(:user, email: "csv@example.com", name: "CSV用户")

      get "/api/v1/admin/exports/users", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include("邮箱")
      expect(response.body).to include("csv@example.com")
      expect(response.body.bytes.first(3)).to eq([ 0xEF, 0xBB, 0xBF ])
    end

    it "导出内容 CSV" do
      create(:note, title: "导出测试内容", status: :published)

      get "/api/v1/admin/exports/notes", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("导出测试内容")
    end

    it "导出举报 CSV" do
      note = create(:note, status: :published)
      create(:report, note: note)

      get "/api/v1/admin/exports/reports", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("举报对象")
    end
  end

  describe "素材库" do
    let(:dir) { Rails.root.join("public", "uploads", "notes") }
    let(:filename) { "spec-media-#{SecureRandom.hex(4)}.png" }
    let(:url) { "#{UploadStorage.public_base}/uploads/notes/#{filename}" }

    before do
      FileUtils.mkdir_p(dir)
      File.binwrite(dir.join(filename), "fakepng")
      MediaAsset.create!(
        url: url,
        storage_key: "notes/#{filename}",
        filename: filename,
        content_type: "image/png",
        byte_size: 7
      )
    end

    after do
      FileUtils.rm_f(dir.join(filename))
    end

    it "列出素材" do
      get "/api/v1/admin/note_images", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      item = json_body["items"].find { |row| row["name"] == filename }
      expect(item).to be_present
      expect(item["url"]).to include("uploads/notes/#{filename}")
    end

    it "删除素材" do
      delete "/api/v1/admin/note_images", params: { url: url }, headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(File.exist?(dir.join(filename))).to be(false)
    end
  end
end
