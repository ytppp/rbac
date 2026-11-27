# 内容频道：可改名、排序、配图标、下线。
# notes.channel 保留展示名（改名时同步），channel_id 用于关联频道状态。
class Channel < ApplicationRecord
  STATUSES = { enabled: 0, disabled: 1 }.freeze
  enum :status, STATUSES, validate: true

  has_many :notes, foreign_key: :channel_id, dependent: :nullify, inverse_of: :channel_ref

  validates :name, presence: true, length: { maximum: 30 }, uniqueness: { case_sensitive: false }
  validates :icon, length: { maximum: 20 }
  validates :sort, numericality: { only_integer: true }

  scope :sorted, -> { order(sort: :asc, id: :asc) }
  scope :enabled_channels, -> { where(status: :enabled) }

  # 改名后同步历史内容的展示频道名，避免 app 里出现新旧两个名字
  after_update :sync_note_channel_names, if: :saved_change_to_name?

  private

  def sync_note_channel_names
    notes.update_all(channel: name)
  end
end
