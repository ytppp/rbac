require "rails_helper"

RSpec.describe "内容定时发布", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let(:reviewer) do
    user = create(:user)
    user.roles << create(
      :role,
      code: "review_scheduler",
      permission_codes: %w[content:review:list content:review:approve]
    )
    user
  end

  describe "POST /api/v1/admin/reviews/:id/approve" do
    it "指定未来时间时进入已排期并入队，而不是立即发布" do
      note = create(:note, status: :pending)
      scheduled_at = 2.hours.from_now

      expect {
        post "/api/v1/admin/reviews/#{note.id}/approve",
             params: { scheduled_at: scheduled_at.iso8601 },
             headers: auth_headers(reviewer),
             as: :json
      }.to have_enqueued_job(NotePublishJob)

      expect(response).to have_http_status(:ok)
      note.reload
      expect(note.status).to eq("scheduled")
      expect(note.scheduled_at).to be_within(1.second).of(scheduled_at)
    end

    it "不传时间时保持立即发布" do
      note = create(:note, status: :pending)

      post "/api/v1/admin/reviews/#{note.id}/approve", headers: auth_headers(reviewer), as: :json

      expect(response).to have_http_status(:ok)
      expect(note.reload.status).to eq("published")
      expect(note.scheduled_at).to be_nil
    end

    it "过去时间返回 422 且状态不变" do
      note = create(:note, status: :pending)

      post "/api/v1/admin/reviews/#{note.id}/approve",
           params: { scheduled_at: 1.hour.ago.iso8601 },
           headers: auth_headers(reviewer),
           as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(note.reload.status).to eq("pending")
    end

    it "非法时间格式返回 422" do
      note = create(:note, status: :pending)

      post "/api/v1/admin/reviews/#{note.id}/approve",
           params: { scheduled_at: "not-a-time" },
           headers: auth_headers(reviewer),
           as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(note.reload.status).to eq("pending")
    end
  end

  describe "NotePublishJob" do
    it "到点后发布并写定时发布流水" do
      note = create(:note, status: :scheduled, scheduled_at: 1.hour.from_now)
      note.update_columns(scheduled_at: 1.minute.ago)

      NotePublishJob.perform_now(note.id)

      note.reload
      expect(note.status).to eq("published")
      expect(note.scheduled_at).to be_nil
      expect(note.note_reviews.timeline.last.action).to eq("schedule_publish")
    end

    it "非排期状态直接空跑" do
      note = create(:note, status: :pending)

      NotePublishJob.perform_now(note.id)

      expect(note.reload.status).to eq("pending")
    end
  end

  it "公开接口不返回已排期内容" do
    note = create(:note, status: :scheduled, scheduled_at: 1.hour.from_now)

    get "/api/v1/notes"

    expect(json_body["items"].map { |item| item["id"] }).not_to include(note.id)
  end

  it "管理员可以取消排期，清空 scheduled_at 并记录流水" do
    note = create(:note, status: :scheduled, scheduled_at: 1.hour.from_now)

    patch "/api/v1/admin/notes/#{note.id}",
          params: { status: "pending" },
          headers: auth_headers(admin),
          as: :json

    expect(response).to have_http_status(:ok)
    note.reload
    expect(note.status).to eq("pending")
    expect(note.scheduled_at).to be_nil
    expect(note.note_reviews.timeline.last.action).to eq("unschedule")
  end

  it "修改已排期内容的正文会自动回到待审并取消原排期" do
    note = create(:note, status: :scheduled, scheduled_at: 1.hour.from_now, title: "排期标题")

    patch "/api/v1/admin/notes/#{note.id}",
          params: { title: "排期标题（改）" },
          headers: auth_headers(admin),
          as: :json

    expect(response).to have_http_status(:ok)
    note.reload
    expect(note.status).to eq("pending")
    expect(note.scheduled_at).to be_nil
    expect(note.note_reviews.timeline.last.action).to eq("auto_pending")
  end
end
