# 图片资产表：记录素材的上传人、尺寸、大小，用于素材库管理与引用保护。
class CreateMediaAssets < ActiveRecord::Migration[7.1]
  def up
    create_table :media_assets do |t|
      t.string :url, null: false
      t.string :storage_key, null: false
      t.string :filename
      t.string :content_type
      t.bigint :byte_size, default: 0, null: false
      t.integer :width
      t.integer :height
      t.string :scope, default: "notes", null: false
      t.bigint :uploader_id
      t.timestamps
    end

    add_index :media_assets, :url, unique: true
    add_index :media_assets, :uploader_id
    add_index :media_assets, :created_at

    backfill_existing_files
  end

  def down
    drop_table :media_assets
  end

  private

  # 把历史素材文件登记进资产表，尺寸留空，后续可按需补算
  def backfill_existing_files
    dir = Rails.root.join("public", "uploads", "notes")
    return unless Dir.exist?(dir)

    base = ENV.fetch("PUBLIC_UPLOAD_BASE", ENV.fetch("PUBLIC_API_ORIGIN", "http://localhost:3000")).sub(%r{/+\z}, "")
    now = Time.current
    rows = []

    Dir.children(dir).each do |name|
      next unless name.match?(/\A[\w.-]+\.(?:png|jpg|webp)\z/i)

      path = dir.join(name)
      next unless File.file?(path)

      url = "#{base}/uploads/notes/#{name}"
      next if select_value("SELECT 1 FROM media_assets WHERE url = #{connection.quote(url)} LIMIT 1")

      rows << {
        url: url,
        storage_key: "notes/#{name}",
        filename: name,
        content_type: content_type_for(name),
        byte_size: File.size(path),
        scope: "notes",
        created_at: now,
        updated_at: now
      }
    end

    return if rows.empty?

    klass = Class.new(ActiveRecord::Base) { self.table_name = "media_assets" }
    klass.insert_all(rows)
  end

  def content_type_for(name)
    case File.extname(name).downcase
    when ".png" then "image/png"
    when ".jpg", ".jpeg" then "image/jpeg"
    else "image/webp"
    end
  end
end
