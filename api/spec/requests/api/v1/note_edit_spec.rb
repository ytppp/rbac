require "rails_helper"

RSpec.describe "后台编辑内容", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let(:author) do
    user = create(:user, name: "作者")
    user.roles << create(:role, code: "author_editor", permission_codes: %w[content:note:list content:note:update])
    user
  end

  describe "作者编辑自己的内容" do
    it "已发布内容编辑后自动打回待审，app 端暂时看不到" do
      note = create(:note, user: author, status: :published, title: "旧标题")

      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "作者修改后的标题" },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:ok)

      note.reload
      expect(note.title).to eq("作者修改后的标题")
      expect(note.status).to eq("pending")

      review = note.note_reviews.timeline.last
      expect(review.action).to eq("auto_pending")
      expect(review.reviewer).to be_nil
      expect(review.reason).to be_present

      get "/api/v1/notes"
      expect(json_body["items"].map { |item| item["id"] }).not_to include(note.id)
    end

    it "没有实际改动时保存不会触发重审" do
      note = create(:note, user: author, status: :published, title: "保持不变")

      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "保持不变", content: note.content },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(note.reload.status).to eq("published")
    end

    it "已发布内容可以选择保存为草稿，暂停线上展示且不进入待审" do
      note = create(:note, user: author, status: :published, title: "旧标题")

      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "草稿版标题", save_as_draft: true },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:ok)

      note.reload
      expect(note.title).to eq("草稿版标题")
      expect(note.status).to eq("draft")

      review = note.note_reviews.timeline.last
      expect(review.action).to eq("save_draft")
      expect(review.reviewer).to eq(author)

      # app 端下线
      get "/api/v1/notes"
      expect(json_body["items"].map { |item| item["id"] }).not_to include(note.id)

      # 草稿可以继续反复编辑，状态保持 draft
      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "草稿二次编辑" },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:ok)
      expect(note.reload.status).to eq("draft")
      expect(note.title).to eq("草稿二次编辑")
    end

    it "只有作者本人可以使用保存为草稿" do
      other = create(:user, name: "其他作者")
      other.roles << author.roles.first
      note = create(:note, user: author, status: :published)

      patch "/api/v1/admin/notes/#{note.id}",
            params: { save_as_draft: true },
            headers: auth_headers(other),
            as: :json

      expect(response).to have_http_status(:forbidden)
      expect(note.reload.status).to eq("published")
    end

    it "非已发布内容不能使用保存为草稿" do
      note = create(:note, user: author, status: :draft)

      patch "/api/v1/admin/notes/#{note.id}",
            params: { save_as_draft: true },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:forbidden)
      expect(note.reload.status).to eq("draft")
    end

    it "不能编辑别人的已发布内容" do
      other = create(:user, name: "其他作者")
      other.roles << author.roles.first
      note = create(:note, user: author, status: :published)

      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "越权修改" },
            headers: auth_headers(other),
            as: :json

      expect(response).to have_http_status(:forbidden)
      expect(note.reload.title).not_to eq("越权修改")
    end

    it "不能编辑已下架内容" do
      note = create(:note, user: author, status: :archived)

      patch "/api/v1/admin/notes/#{note.id}",
            params: { title: "修改下架内容" },
            headers: auth_headers(author),
            as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  it "超级管理员编辑已发布内容同样进入待审，审核通过后才重新发布" do
    note = create(:note, status: :published, title: "旧标题")

    patch "/api/v1/admin/notes/#{note.id}",
          params: { title: "新标题", status: "published" },
          headers: auth_headers(admin),
          as: :json

    expect(response).to have_http_status(:ok)

    note.reload
    expect(note.title).to eq("新标题")
    expect(note.status).to eq("pending")

    review = note.note_reviews.timeline.last
    expect(review.action).to eq("auto_pending")
    expect(review.reviewer).to be_nil

    # 待审期间 app 端看不到
    get "/api/v1/notes"
    expect(json_body["items"].map { |item| item["title"] }).not_to include("新标题")

    # 审核管理通过后才重新发布
    post "/api/v1/admin/reviews/#{note.id}/approve", headers: auth_headers(admin), as: :json
    expect(response).to have_http_status(:ok)
    expect(note.reload.status).to eq("published")

    get "/api/v1/notes"
    expect(json_body["items"].map { |item| item["title"] }).to include("新标题")
  end

  it "管理员人工改状态未填原因时写入默认原因" do
    note = create(:note, status: :draft, title: "草稿")

    patch "/api/v1/admin/notes/#{note.id}",
          params: { title: "草稿", status: "archived" },
          headers: auth_headers(admin),
          as: :json

    expect(response).to have_http_status(:ok)

    note.reload
    expect(note.status).to eq("archived")

    review = note.note_reviews.timeline.last
    expect(review.action).to eq("force_publish")
    expect(review.reason).to be_present
  end

  it "手动变更为 rejected 时记录 reject 流水" do
    note = create(:note, status: :pending, title: "待审内容")

    patch "/api/v1/admin/notes/#{note.id}",
          params: { title: "待审内容", status: "rejected" },
          headers: auth_headers(admin),
          as: :json

    expect(response).to have_http_status(:ok)

    review = note.reload.note_reviews.timeline.last
    expect(review.action).to eq("reject")
    expect(review.reason).to be_present
  end
end
