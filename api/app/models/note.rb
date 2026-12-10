# 内容模型，对应 notes 表（首页瀑布流卡片）。
class Note < ApplicationRecord
  # 虚拟频道「推荐」，并非真实 channel 值，仅作约定
  ALL_CHANNEL = "推荐".freeze

  # 内容状态：草稿 / 待审 / 已发布 / 已下架 / 已驳回 / 已排期
  # 已驳回：审核未通过，作者可编辑后重新提交
  # 已排期：审核已通过，等待 scheduled_at 到点自动发布；app 端仍然不可见
  STATUSES = { draft: 0, pending: 1, published: 2, archived: 3, rejected: 4, scheduled: 5 }.freeze
  enum :status, STATUSES, validate: true

  validates :title, presence: true, length: { maximum: 100 }
  validates :cover_url, presence: true
  validates :author_name, presence: true, length: { maximum: 50 }
  validates :channel, presence: true, length: { maximum: 30 }
  validates :avatar_color,
            presence: true,
            format: { with: /\A#[0-9a-fA-F]{6}\z/, message: "必须是 #RRGGBB 格式" }
  validates :likes_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :cover_ratio, numericality: { greater_than: 0 }
  # 排期态必须有未来发布时间，避免出现「已排期但永远不会发布」的脏数据
  validate :scheduled_at_must_be_future

  # likes_count 由 NoteLike 的 counter_cache 自动维护，无需手动处理
  has_many :note_likes, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :note_favorites, dependent: :destroy
  # 标签：用户发布时可直接创建，后台统一维护
  has_many :note_tags, dependent: :destroy
  has_many :tags, through: :note_tags
  has_many :reports, dependent: :destroy
  # 审核流水：每次状态变更写一条
  has_many :note_reviews, dependent: :destroy

  # 作者：管理后台新建内容时挂到当前登录用户上；历史数据允许为空
  belongs_to :user, optional: true

  # 频道关联：channel_id 决定频道状态（下线后内容不再出现在 app），
  # channel 字符串保留为展示名，改名时由 Channel 反向同步。
  belongs_to :channel_ref, class_name: "Channel", foreign_key: :channel_id, optional: true

  # 只改 channel 字符串时自动解析 / 创建频道，兼容 seeds、factory 和历史脚本
  before_validation :resolve_channel_ref

  # 社区端用 v-html 渲染 sections 里的 html，写入前必须净化：
  # 否则内容作者可以塞入脚本，在读者浏览器里执行（存储型 XSS）
  before_save :sanitize_sections_html, if: :will_save_change_to_sections?

  scope :sorted, -> { order(sort: :asc, id: :asc) }

  # app 首页排序：置顶 > 推荐 > 手动排序 > id
  scope :feed_order, -> { order(pinned: :desc, recommended: :desc, sort: :asc, id: :asc) }

  # 标签页 / 频道页的「热门」排序：先按点赞数，再按新发布
  scope :hot_order, -> { order(likes_count: :desc, id: :desc) }

  # app 端只暴露已发布内容
  scope :published, -> { where(status: :published) }

  # 只展示启用中的频道；频道下线后，其内容整批从 app 消失
  scope :in_enabled_channels, -> { joins(:channel_ref).merge(Channel.enabled_channels) }

  scope :in_channel, ->(channel) {
    next all if channel.blank? || channel == ALL_CHANNEL

    where(channel: channel)
  }

  # 按标签名筛选；同一条内容命中多个标签时去重
  scope :with_tag, ->(name) {
    next all if name.blank?

    where(id: NoteTag.joins(:tag).where(tags: { name: name.to_s.strip }).select(:note_id))
  }

  scope :search, ->(keyword) {
    next all if keyword.blank?

    pattern = "%#{sanitize_sql_like(keyword.to_s.strip)}%"
    where(
      "notes.title ILIKE :pattern OR notes.author_name ILIKE :pattern OR notes.channel ILIKE :pattern",
      pattern: pattern
    )
  }

  # 不用 DISTINCT：Postgres 要求 ORDER BY 的列出现在 SELECT 列表中
  # 注意：app 端的频道列表只包含已发布内容的频道，draft/rejected 的频道不上首页
  def self.channel_list
    [ALL_CHANNEL] + published.sorted.pluck(:channel).uniq
  end

  # 后台（admin）需要所有状态内容的频道，便于筛选
  def self.channel_list_all
    [ALL_CHANNEL] + sorted.pluck(:channel).uniq
  end

  # 正文允许的标签与属性：覆盖排版与图片所需的子集，
  # script / style / iframe / on* 事件属性都会在净化时被丢弃
  CONTENT_ALLOWED_TAGS = %w[
    p br hr strong b em i u s del ins span div
    h2 h3 h4 ul ol li blockquote code pre
    a img figure figcaption
    table thead tbody tr th td
  ].freeze
  CONTENT_ALLOWED_ATTRIBUTES = %w[href src alt title class].freeze

  def self.html_sanitizer
    @html_sanitizer ||= Rails::HTML5::SafeListSanitizer.new
  end

  def self.sanitize_html(html)
    html_sanitizer.sanitize(
      html.to_s,
      tags: CONTENT_ALLOWED_TAGS,
      attributes: CONTENT_ALLOWED_ATTRIBUTES
    )
  end

  # 净化整段 sections（历史数据清洗脚本也复用它），只处理 html 字段
  def self.sanitize_sections(value)
    Array(value).map do |section|
      next section unless section.is_a?(Hash)

      hash = section.to_h.stringify_keys
      next hash if hash["html"].blank?

      hash.merge("html" => sanitize_html(hash["html"]))
    end
  end

  private

  def sanitize_sections_html
    self.sections = self.class.sanitize_sections(sections)
  end

  def scheduled_at_must_be_future
    return unless scheduled?

    if scheduled_at.blank?
      errors.add(:scheduled_at, "定时发布必须设置发布时间")
    elsif scheduled_at <= Time.current
      errors.add(:scheduled_at, "定时发布时间必须晚于当前时间")
    end
  end

  def resolve_channel_ref
    return if channel.blank?

    self.channel_ref = Channel.find_or_create_by!(name: channel) do |record|
      record.icon = ""
      record.sort = 0
      record.status = :enabled
    end
    self.channel = channel_ref.name
  end
end
