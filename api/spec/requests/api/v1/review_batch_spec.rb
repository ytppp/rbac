require "rails_helper"

RSpec.describe "审核批量操作 / 超时提醒 / 工作量统计", type: :request do
  let(:reviewer) { create(:user, role_codes: []) }

  before do
    reviewer.roles << create(
      :role,
      code: "review_ops",
      permission_codes: %w[
        content:review:list content:review:approve content:review:reject content:review:history
      ]
    )
  end

  describe "GET /api/v1/admin/reviews/:id" do
    it "审核员可以查看完整正文与分段图片" do
      note = create(
        :note,
        status: :pending,
        title: "待审详情",
        content: "正文内容",
        sections: [ { "title" => "第一段", "content" => "分段正文", "images" => [ "https://example.com/a.png" ] } ]
      )

      get "/api/v1/admin/reviews/#{note.id}", headers: auth_headers(reviewer)

      expect(response).to have_http_status(:ok)
      expect(json_body["title"]).to eq("待审详情")
      expect(json_body["content"]).to eq("正文内容")
      expect(json_body["sections"].first["images"]).to eq([ "https://example.com/a.png" ])
      expect(json_body["status"]).to eq("pending")
    end

    it "无审核权限不能查看" do
      note = create(:note, status: :pending)
      outsider = create(:user, role_codes: [])

      get "/api/v1/admin/reviews/#{note.id}", headers: auth_headers(outsider)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "POST /api/v1/admin/reviews/batch" do
    it "批量通过待审内容" do
      notes = create_list(:note, 3, status: :pending)

      post "/api/v1/admin/reviews/batch",
           params: { ids: notes.map(&:id), operation: "approve" },
           headers: auth_headers(reviewer),
           as: :json

      expect(response).to have_http_status(:ok)
      expect(json_body["processed"]).to eq(3)
      expect(notes.map { |note| note.reload.status }).to all(eq("published"))
    end

    it "非待审内容会被跳过" do
      pending_note = create(:note, status: :pending)
      published_note = create(:note, status: :published)

      post "/api/v1/admin/reviews/batch",
           params: { ids: [ pending_note.id, published_note.id ], operation: "approve" },
           headers: auth_headers(reviewer),
           as: :json

      expect(json_body["processed"]).to eq(1)
      expect(json_body["skipped"]).to eq(1)
      expect(published_note.reload.status).to eq("published")
    end

    it "批量驳回必须带原因" do
      note = create(:note, status: :pending)

      post "/api/v1/admin/reviews/batch",
           params: { ids: [ note.id ], operation: "reject" },
           headers: auth_headers(reviewer),
           as: :json

      expect(response).to have_http_status(:bad_request)
      expect(note.reload.status).to eq("pending")
    end
  end

  describe "超时与统计" do
    it "超过 SLA 的待审内容被标记 overdue" do
      note = create(:note, status: :pending)
      NoteReview.create!(
        note: note,
        from_status: Note::STATUSES[:draft],
        to_status: Note::STATUSES[:pending],
        action: "submit",
        reviewer: reviewer,
        created_at: 30.hours.ago
      )

      get "/api/v1/admin/reviews", params: { scope: "pending" }, headers: auth_headers(reviewer)

      item = json_body["items"].find { |row| row["id"] == note.id }
      expect(item["overdue"]).to be(true)
      expect(item["waiting_hours"]).to be > 24
      expect(json_body["summary"]["overdue"]).to be >= 1
      expect(json_body["sla_hours"]).to eq(24)
    end

    it "overdue=true 只返回超时项" do
      overdue_note = create(:note, status: :pending)
      NoteReview.create!(
        note: overdue_note, from_status: Note::STATUSES[:draft], to_status: Note::STATUSES[:pending],
        action: "submit", reviewer: reviewer, created_at: 30.hours.ago
      )

      fresh_note = create(:note, status: :pending)
      NoteReview.create!(
        note: fresh_note, from_status: Note::STATUSES[:draft], to_status: Note::STATUSES[:pending],
        action: "submit", reviewer: reviewer, created_at: 1.hour.ago
      )

      get "/api/v1/admin/reviews",
          params: { scope: "pending", overdue: true },
          headers: auth_headers(reviewer)

      ids = json_body["items"].map { |row| row["id"] }
      expect(ids).to include(overdue_note.id)
      expect(ids).not_to include(fresh_note.id)
    end

    it "stats 返回我的处理量与团队排行" do
      note = create(:note, status: :published)
      NoteReview.create!(
        note: note, from_status: Note::STATUSES[:pending], to_status: Note::STATUSES[:published],
        action: "approve", reviewer: reviewer
      )

      get "/api/v1/admin/reviews/stats", headers: auth_headers(reviewer)

      expect(response).to have_http_status(:ok)
      expect(json_body["mine"]["total"]).to eq(1)
      expect(json_body["mine"]["approved"]).to eq(1)
      expect(json_body["team"].first["id"]).to eq(reviewer.id)
      expect(json_body["team"].first["processed"]).to eq(1)
    end
  end
end
