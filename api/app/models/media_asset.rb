# 图片资产：素材库中每张图片的元数据与引用统计。
# 删除前通过 reference_count 判断是否仍被内容引用，避免删掉线上正在使用的图片。
class MediaAsset < ApplicationRecord
  belongs_to :uploader, class_name: "User", optional: true

  validates :url, presence: true, uniqueness: true
  validates :storage_key, presence: true
  validates :byte_size, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  scope :search, ->(keyword) {
    next all if keyword.blank?

    pattern = "%#{sanitize_sql_like(keyword.to_s.strip)}%"
    where("media_assets.filename ILIKE :pattern OR media_assets.url ILIKE :pattern", pattern: pattern)
  }

  # 未被任何内容引用的素材：封面、正文或分段 JSON 中出现该 URL
  scope :unused, -> {
    where(<<~SQL.squish)
      NOT EXISTS (
        SELECT 1 FROM notes
        WHERE notes.cover_url = media_assets.url
          OR notes.content LIKE '%' || media_assets.url || '%'
          OR notes.sections::text LIKE '%' || media_assets.url || '%'
      )
    SQL
  }

  # 单张图片当前被多少条内容引用
  def reference_count
    pattern = "%#{self.class.sanitize_sql_like(url)}%"
    Note.where(
      "cover_url = :url OR content LIKE :pattern OR sections::text LIKE :pattern",
      url: url,
      pattern: pattern
    ).count
  end
end
