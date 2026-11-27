require "rails_helper"

RSpec.describe "举报接口", type: :request do
  let(:author) { create(:user, name: "作者") }
  let(:visitor) { create(:user, name: "路人") }

  describe "POST /api/v1/notes/:id/reports" do
    it "不能举报自己的内容" do
      note = create(:note, user: author, status: :published)

      expect do
        post "/api/v1/notes/#{note.id}/reports",
             params: { reason: "spam" },
             headers: auth_headers(author),
             as: :json
      end.not_to change(Report, :count)

      expect(response).to have_http_status(:forbidden)
      expect(json_body["error"]).to include("自己")
    end

    it "可以举报别人的内容" do
      note = create(:note, user: author, status: :published)

      expect do
        post "/api/v1/notes/#{note.id}/reports",
             params: { reason: "spam" },
             headers: auth_headers(visitor),
             as: :json
      end.to change(Report, :count).by(1)

      expect(response).to have_http_status(:created)
    end
  end

  describe "POST /api/v1/comments/:id/reports" do
    it "不能举报自己的评论" do
      note = create(:note, status: :published)
      comment = create(:comment, note: note, user: author)

      expect do
        post "/api/v1/comments/#{comment.id}/reports",
             params: { reason: "spam" },
             headers: auth_headers(author),
             as: :json
      end.not_to change(Report, :count)

      expect(response).to have_http_status(:forbidden)
      expect(json_body["error"]).to include("自己")
    end

    it "可以举报别人的评论" do
      note = create(:note, status: :published)
      comment = create(:comment, note: note, user: author)

      expect do
        post "/api/v1/comments/#{comment.id}/reports",
             params: { reason: "spam" },
             headers: auth_headers(visitor),
             as: :json
      end.to change(Report, :count).by(1)

      expect(response).to have_http_status(:created)
    end
  end
end
