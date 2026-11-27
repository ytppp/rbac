require "rails_helper"

RSpec.describe "个人中心内容列表", type: :request do
  let(:author) { create(:user) }

  describe "我的发布" do
    it "包含自己的已下架内容，并返回状态" do
      published = create(:note, title: "已发布内容", user: author, status: :published)
      archived = create(:note, title: "被下架内容", user: author, status: :archived)
      create(:note, title: "别人的内容", user: create(:user), status: :published)

      get "/api/v1/me/notes", headers: auth_headers(author)

      expect(response).to have_http_status(:ok)
      items = json_body["items"]
      expect(items.map { |item| item["title"] }).to contain_exactly(published.title, archived.title)

      archived_item = items.find { |item| item["id"] == archived.id }
      expect(archived_item["status"]).to eq("archived")
    end
  end

  describe "收藏 / 点赞" do
    before do
      @published = create(:note, title: "正常内容", status: :published)
      @archived = create(:note, title: "已下架内容", status: :archived)
      @offline = create(:note, title: "频道下线内容", status: :published)
      Channel.find_by!(name: @offline.channel).update!(status: :disabled)

      [ @published, @archived, @offline ].each do |note|
        NoteFavorite.create!(user: author, note: note)
        NoteLike.create!(user: author, note: note)
      end
    end

    it "收藏只返回仍可访问的内容" do
      get "/api/v1/me/favorites", headers: auth_headers(author)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["title"] }).to eq([ "正常内容" ])
    end

    it "点赞只返回仍可访问的内容" do
      get "/api/v1/me/likes", headers: auth_headers(author)

      expect(response).to have_http_status(:ok)
      expect(json_body["items"].map { |item| item["title"] }).to eq([ "正常内容" ])
    end
  end
end
