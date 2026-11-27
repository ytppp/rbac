require "rails_helper"

RSpec.describe "举报处理闭环", type: :request do
  include ActiveJob::TestHelper

  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let(:author) { create(:user) }
  let(:reporter) { create(:user) }
  let(:note) { create(:note, user: author, author_name: author.name, status: :published) }
  let(:report) { create(:report, note: note, user: reporter) }

  describe "处置动作" do
    it "警告作者：举报置为已处理，并同时通知作者与举报人" do
      perform_enqueued_jobs do
        patch "/api/v1/admin/reports/#{report.id}",
              params: { disposition: "warn_author" },
              headers: auth_headers(admin),
              as: :json
      end

      expect(response).to have_http_status(:ok)
      expect(report.reload.status).to eq("resolved")
      expect(report.handled_by).to eq(admin.id)
      expect(Notification.where(user: author, action: "warn")).to exist
      expect(Notification.where(user: reporter, action: "report")).to exist
    end

    it "下架内容：内容变为 archived，作者收到审核通知" do
      perform_enqueued_jobs do
        patch "/api/v1/admin/reports/#{report.id}",
              params: { disposition: "archive_note" },
              headers: auth_headers(admin),
              as: :json
      end

      expect(response).to have_http_status(:ok)
      expect(note.reload.status).to eq("archived")
      expect(Notification.where(user: author, action: "review")).to exist
      expect(Notification.where(user: reporter, action: "report")).to exist
    end

    it "封禁用户：作者账号被禁用" do
      patch "/api/v1/admin/reports/#{report.id}",
            params: { disposition: "ban_user" },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(author.reload.status).to eq("disabled")
    end

    it "驳回举报：状态置为 ignored，不做业务处置" do
      perform_enqueued_jobs do
        patch "/api/v1/admin/reports/#{report.id}",
              params: { disposition: "reject" },
              headers: auth_headers(admin),
              as: :json
      end

      expect(response).to have_http_status(:ok)
      expect(report.reload.status).to eq("ignored")
      expect(note.reload.status).to eq("published")
      expect(Notification.where(user: reporter, action: "report")).to exist
    end

    it "删除评论：评论被删除" do
      comment = create(:comment, note: note, user: author)
      comment_report = create(:report, :comment, comment: comment, user: reporter)

      patch "/api/v1/admin/reports/#{comment_report.id}",
            params: { disposition: "delete_comment" },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(Comment.where(id: comment.id)).not_to exist
    end

    it "不能封禁超级管理员账号" do
      super_author = create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ])
      protected_note = create(:note, user: super_author, author_name: super_author.name, status: :published)
      protected_report = create(:report, note: protected_note, user: reporter)

      patch "/api/v1/admin/reports/#{protected_report.id}",
            params: { disposition: "ban_user" },
            headers: auth_headers(admin),
            as: :json

      expect(response).to have_http_status(:forbidden)
      expect(super_author.reload.status).to eq("enabled")
    end
  end
end
