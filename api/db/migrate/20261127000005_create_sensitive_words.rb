class CreateSensitiveWords < ActiveRecord::Migration[7.1]
  # 敏感词库：命中后按 *** 替换，词库变更后清缓存即时生效
  def change
    create_table :sensitive_words do |t|
      t.string :word, null: false
      t.boolean :enabled, null: false, default: true
      t.bigint :created_by
      t.timestamps
    end
    add_index :sensitive_words, :word, unique: true
    add_index :sensitive_words, :enabled
  end
end
