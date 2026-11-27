class SyncNoteAuthorNames < ActiveRecord::Migration[7.1]
  # 历史数据修复：昵称改名后，已发布内容仍显示旧署名。
  # 以 users.name 为准回填 notes.author_name（作者已删除的内容保持原样）。
  def up
    execute <<~SQL
      UPDATE notes
      SET author_name = users.name
      FROM users
      WHERE notes.user_id = users.id
        AND notes.author_name IS DISTINCT FROM users.name
    SQL
  end

  def down
    # 昵称同步属于数据修复，不回滚
  end
end
