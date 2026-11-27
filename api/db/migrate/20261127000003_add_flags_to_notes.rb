class AddFlagsToNotes < ActiveRecord::Migration[7.1]
  # 运营标记：推荐 / 置顶 / 加精
  def change
    add_column :notes, :recommended, :boolean, null: false, default: false
    add_column :notes, :pinned, :boolean, null: false, default: false
    add_column :notes, :featured, :boolean, null: false, default: false
    add_index :notes, %i[pinned recommended]
  end
end
