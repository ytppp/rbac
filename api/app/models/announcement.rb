# 公告 / 站内信：target=all 表示全员公告，target=user 表示给指定用户发消息。
# 实际投递记录落在 notifications 表，这里保存发送内容与发送结果。
class Announcement < ApplicationRecord
  TARGETS = { all: 0, user: 1 }.freeze
  # target 的枚举值 all 会和 ActiveRecord 的 .all 冲突，加前缀生成 target_all? / target_user?
  enum :target, TARGETS, validate: true, prefix: true

  belongs_to :user, optional: true
  belongs_to :sender, class_name: "User"
  has_many :notifications, dependent: :nullify

  validates :title, presence: true, length: { maximum: 80 }
  validates :body, presence: true, length: { maximum: 2000 }
  validates :user_id, presence: true, if: :target_user?
end
