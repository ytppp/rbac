class CreateChannelsAndAddChannelRefToNotes < ActiveRecord::Migration[7.1]
  # 把原先写死在 notes.channel 里的字符串抽成独立频道表：
  # 频道可改名、排序、配图标、下线；notes.channel 保留为展示名（改名时同步），
  # channel_id 用于关联频道状态，避免下线频道的内容继续出现在 app。
  def up
    create_table :channels do |t|
      t.string :name, null: false
      t.string :icon, null: false, default: ""
      t.integer :sort, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.timestamps
    end
    add_index :channels, :name, unique: true
    add_index :channels, :sort

    add_reference :notes, :channel, foreign_key: true

    execute <<~SQL
      INSERT INTO channels (name, icon, sort, status, created_at, updated_at)
      SELECT DISTINCT channel, '', 0, 0, NOW(), NOW()
      FROM notes
      WHERE channel IS NOT NULL AND channel <> ''
      ON CONFLICT (name) DO NOTHING
    SQL

    execute <<~SQL
      UPDATE notes
      SET channel_id = channels.id
      FROM channels
      WHERE notes.channel = channels.name
        AND notes.channel_id IS NULL
    SQL
  end

  def down
    remove_reference :notes, :channel, foreign_key: true
    drop_table :channels
  end
end
