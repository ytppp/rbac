require "rails_helper"
require "tmpdir"

RSpec.describe LocalUploadsMigrator do
  let(:cdn) { "https://cdn.example.com" }
  let(:uploader) { ->(_path, key) { "#{cdn}/#{key}" } }
  let(:logger) { Logger.new(File::NULL) }

  around do |example|
    old_public = ENV["S3_PUBLIC_BASE"]
    ENV["S3_PUBLIC_BASE"] = cdn
    example.run
  ensure
    ENV["S3_PUBLIC_BASE"] = old_public
  end

  # 造一个临时 uploads 目录：两张图片 + 一个应被忽略的文本文件
  def with_source
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "notes"))
      FileUtils.mkdir_p(File.join(dir, "avatars"))
      File.binwrite(File.join(dir, "notes", "a.png"), "\x89PNG\r\n\x1a\n".b)
      File.binwrite(File.join(dir, "avatars", "b.jpg"), "\xFF\xD8\xFF".b)
      File.binwrite(File.join(dir, "notes", "readme.txt"), "ignore")
      yield dir
    end
  end

  it "演练模式只统计，不上传也不写库" do
    with_source do |dir|
      note = create(:note, cover_url: "http://localhost:3000/uploads/notes/a.png")

      report = described_class.new(dry_run: true, source_root: dir, uploader: uploader, logger: logger).call

      expect(report.scanned).to eq(2)
      expect(report.uploaded).to eq(2)
      expect(report.updated).to eq(0)
      expect(note.reload.cover_url).to eq("http://localhost:3000/uploads/notes/a.png")
    end
  end

  it "把本地地址替换为对象存储地址，外链保持原样" do
    with_source do |dir|
      asset = MediaAsset.create!(
        url: "http://localhost:3000/uploads/notes/a.png",
        storage_key: "notes/a.png",
        byte_size: 10
      )
      user = create(:user, avatar_url: "http://localhost:3000/uploads/avatars/b.jpg")
      note = create(
        :note,
        cover_url: "http://localhost:3000/uploads/notes/a.png",
        content: "看图 ![x](http://localhost:3000/uploads/notes/a.png) 外链 ![](https://other.example.com/p.png)",
        sections: [ { "type" => "text", "images" => [ "http://localhost:3000/uploads/notes/a.png" ] } ]
      )

      report = described_class.new(dry_run: false, source_root: dir, uploader: uploader, logger: logger).call

      expect(report.uploaded).to eq(2)
      expect(report.updated).to eq(3)

      expect(asset.reload.url).to eq("#{cdn}/notes/a.png")
      expect(user.reload.avatar_url).to eq("#{cdn}/avatars/b.jpg")

      note.reload
      expect(note.cover_url).to eq("#{cdn}/notes/a.png")
      expect(note.content).to include("#{cdn}/notes/a.png")
      expect(note.content).to include("https://other.example.com/p.png")
      expect(note.sections.first["images"]).to eq([ "#{cdn}/notes/a.png" ])
    end
  end

  it "单个文件失败不中断其余文件" do
    with_source do |dir|
      failing = lambda do |_path, key|
        raise "boom" if key.end_with?("a.png")

        "#{cdn}/#{key}"
      end

      report = described_class.new(dry_run: false, source_root: dir, uploader: failing, logger: logger).call

      expect(report.uploaded).to eq(1)
      expect(report.failed).to eq(1)
    end
  end
end
