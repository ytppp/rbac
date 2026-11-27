# 定时发布：审核通过后可以指定未来时间，到点由 NotePublishJob 自动上线。
class AddScheduledAtToNotes < ActiveRecord::Migration[7.1]
  def change
    add_column :notes, :scheduled_at, :datetime
    add_index :notes, :scheduled_at
  end
end
