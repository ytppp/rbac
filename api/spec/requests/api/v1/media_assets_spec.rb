require "rails_helper"
require "tempfile"

RSpec.describe "图片资产与素材库", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }

  def png_upload(width: 2, height: 3)
    data = "\x89PNG\r\n\x1a\n".b
    data << [ 13 ].pack("N") << "IHDR"
    data << [ width, height ].pack("NN")
    data << [ 8, 6, 0, 0, 0 ].pack("C5")
    data << [ 0 ].pack("N")

    file = Tempfile.new([ "upload", ".png" ])
    file.binmode
    file.write(data)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, "image/png", original_filename: "demo.png")
  end

  it "上传图片时登记资产并解析尺寸" do
    expect {
      post "/api/v1/admin/note_images",
           params: { file: png_upload(width: 12, height: 8) },
           headers: auth_headers(admin)
    }.to change(MediaAsset, :count).by(1)

    expect(response).to have_http_status(:created)
    asset = MediaAsset.last
    expect(asset.filename).to eq("demo.png")
    expect(asset.width).to eq(12)
    expect(asset.height).to eq(8)
    expect(asset.byte_size).to be_positive
    expect(asset.uploader).to eq(admin)
  end

  it "被内容引用的图片禁止删除" do
    asset = MediaAsset.create!(url: "https://example.com/used.png", storage_key: "notes/used.png", byte_size: 10)
    create(:note, cover_url: asset.url, status: :published)

    delete "/api/v1/admin/note_images", params: { id: asset.id }, headers: auth_headers(admin)

    expect(response).to have_http_status(:unprocessable_content)
    expect(MediaAsset.exists?(asset.id)).to be(true)
  end

  it "未被引用的图片可以删除" do
    asset = MediaAsset.create!(url: "https://example.com/unused.png", storage_key: "notes/unused.png", byte_size: 10)

    delete "/api/v1/admin/note_images", params: { id: asset.id }, headers: auth_headers(admin)

    expect(response).to have_http_status(:ok)
    expect(MediaAsset.exists?(asset.id)).to be(false)
  end

  it "usage=unused 只返回未被引用的素材" do
    unused = MediaAsset.create!(url: "https://example.com/unused.png", storage_key: "notes/u.png", byte_size: 10)
    used = MediaAsset.create!(url: "https://example.com/used.png", storage_key: "notes/s.png", byte_size: 20)
    create(:note, cover_url: used.url, status: :published)

    get "/api/v1/admin/note_images", params: { usage: "unused" }, headers: auth_headers(admin)

    ids = json_body["items"].map { |item| item["id"] }
    expect(ids).to include(unused.id)
    expect(ids).not_to include(used.id)
    expect(json_body["stats"]["unused_count"]).to eq(1)
  end

  it "批量删除会跳过被引用的图片" do
    unused = MediaAsset.create!(url: "https://example.com/a.png", storage_key: "notes/a.png", byte_size: 10)
    used = MediaAsset.create!(url: "https://example.com/b.png", storage_key: "notes/b.png", byte_size: 10)
    create(:note, cover_url: used.url, status: :published)

    delete "/api/v1/admin/note_images/batch",
           params: { ids: [ unused.id, used.id ] },
           headers: auth_headers(admin),
           as: :json

    expect(response).to have_http_status(:ok)
    expect(json_body["processed"]).to eq(1)
    expect(json_body["skipped"]).to eq(1)
    expect(MediaAsset.exists?(unused.id)).to be(false)
    expect(MediaAsset.exists?(used.id)).to be(true)
  end
end
