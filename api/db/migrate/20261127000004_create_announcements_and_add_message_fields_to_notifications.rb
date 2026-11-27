class CreateAnnouncementsAndAddMessageFieldsToNotifications < ActiveRecord::Migration[7.1]
  # 公告/站内信：一条 announcements 记录保存发送内容，
  # 实际投递落到 notifications（全员公告按用户 fan-out）。
  def change
    create_table :announcements do |t|
      t.string :title, null: false
      t.text :body, null: false
      # 0 全员公告，1 指定用户
      t.integer :target, null: false, default: 0
      t.bigint :user_id
      t.bigint :sender_id, null: false
      t.integer :recipients_count, null: false, default: 0
      t.timestamps
    end
    add_index :announcements, :user_id
    add_index :announcements, :sender_id

    add_column :notifications, :title, :string
    add_column :notifications, :body, :text
    add_column :notifications, :announcement_id, :bigint
    add_index :notifications, :announcement_id
  end
end
