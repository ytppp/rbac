require "rails_helper"

RSpec.describe "图片直传", type: :request do
  let(:admin) { create(:user, role_codes: [ Role::SUPER_ADMIN_CODE ]) }
  let(:s3_client) { double("s3_client") }

  around do |example|
    old_bucket = ENV["S3_BUCKET"]
    old_public = ENV["S3_PUBLIC_BASE"]
    ENV["S3_BUCKET"] = "test-bucket"
    ENV["S3_PUBLIC_BASE"] = "https://cdn.example.com"
    example.run
  ensure
    ENV["S3_BUCKET"] = old_bucket
    ENV["S3_PUBLIC_BASE"] = old_public
  end

  before do
    allow(UploadStorage).to receive(:s3?).and_return(true)
    allow(UploadStorage).to receive(:s3_client).and_return(s3_client)
  end

  describe "POST /api/v1/admin/note_images/presign" do
    def presign(params = {})
      post "/api/v1/admin/note_images/presign",
           params: { filename: "a.png", content_type: "image/png", byte_size: 1024 }.merge(params),
           headers: auth_headers(admin),
           as: :json
    end

    it "返回预签名地址与必须携带的请求头" do
      expect(s3_client).to receive(:presigned_url)
        .with(:put_object, hash_including(:bucket, :key, :content_type, :cache_control, :expires_in))
        .and_return("https://s3.example.com/put")

      presign

      expect(response).to have_http_status(:ok)
      body = json_body
      expect(body["enabled"]).to be(true)
      expect(body["upload_url"]).to eq("https://s3.example.com/put")
      expect(body["public_url"]).to start_with("https://cdn.example.com/notes/")
      expect(body["headers"]["Content-Type"]).to eq("image/png")
    end

    it "本地存储模式返回 enabled=false，让前端回退到服务端上传" do
      allow(UploadStorage).to receive(:s3?).and_return(false)

      presign

      expect(response).to have_http_status(:ok)
      expect(json_body["enabled"]).to be(false)
    end

    it "拒绝非图片类型" do
      presign(content_type: "application/pdf")
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "拒绝超过 5MB 的文件" do
      presign(byte_size: 6.megabytes)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "无上传权限的用户被拒绝" do
      user = create(:user)
      post "/api/v1/admin/note_images/presign",
           params: { content_type: "image/png", byte_size: 1024 },
           headers: auth_headers(user),
           as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "POST /api/v1/admin/note_images/confirm" do
    let(:url) { "https://cdn.example.com/notes/abc.png" }

    def confirm(params = {})
      post "/api/v1/admin/note_images/confirm",
           params: { url: url, filename: "a.png", width: 12, height: 8 }.merge(params),
           headers: auth_headers(admin),
           as: :json
    end

    it "以对象真实元数据登记素材" do
      allow(UploadStorage).to receive(:head)
        .and_return(double(content_length: 2048, content_type: "image/png"))

      expect { confirm }.to change(MediaAsset, :count).by(1)

      expect(response).to have_http_status(:created)
      asset = MediaAsset.last
      expect(asset.url).to eq(url)
      expect(asset.storage_key).to eq("notes/abc.png")
      expect(asset.byte_size).to eq(2048)
      expect(asset.width).to eq(12)
      expect(asset.height).to eq(8)
    end

    it "对象不存在时提示重试" do
      allow(UploadStorage).to receive(:head).and_return(nil)

      confirm

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_body["error"]).to include("尚未上传")
    end

    it "拒绝非本站存储地址" do
      confirm(url: "https://evil.example.com/notes/abc.png")
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "对象超过 5MB 时删除并提示" do
      allow(UploadStorage).to receive(:head)
        .and_return(double(content_length: 6.megabytes, content_type: "image/png"))
      expect(UploadStorage).to receive(:delete).with(url)

      confirm

      expect(response).to have_http_status(:unprocessable_content)
      expect(MediaAsset.exists?(url: url)).to be(false)
    end
  end
end
