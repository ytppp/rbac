require "rails_helper"

RSpec.describe "标签接口（app 模块）", type: :request do
  it "只返回有已发布内容的标签" do
    published = create(:note, title: "海边散步", channel: "旅行")
    published.tags = [ Tag.find_or_create_by!(name: "海边") ]
    draft = create(:note, title: "还没写完", channel: "旅行", status: :draft)
    draft.tags = [ Tag.find_or_create_by!(name: "草稿标签") ]

    get "/api/v1/tags"

    expect(response).to have_http_status(:ok)
    names = json_body["items"].map { |item| item["name"] }
    expect(names).to include("海边")
    expect(names).not_to include("草稿标签")
  end

  it "计数只统计已发布内容" do
    published = create(:note, title: "山间民宿", channel: "旅行")
    published.tags = [ Tag.find_or_create_by!(name: "山野") ]
    draft = create(:note, title: "山野草稿", channel: "旅行", status: :draft)
    draft.tags = [ Tag.find_or_create_by!(name: "山野") ]

    get "/api/v1/tags"

    item = json_body["items"].find { |tag| tag["name"] == "山野" }
    expect(item["notes_count"]).to eq(1)
  end
end
