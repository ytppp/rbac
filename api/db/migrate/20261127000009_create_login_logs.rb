# 登录日志：记录成功 / 失败登录与异常标记，供后台排查与用户提醒。
class CreateLoginLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :login_logs do |t|
      t.bigint :user_id
      t.string :email
      t.string :ip
      t.text :user_agent
      t.boolean :success, default: false, null: false
      t.string :failure_reason
      t.boolean :abnormal, default: false, null: false
      t.string :abnormal_reason
      t.timestamps
    end

    add_index :login_logs, :user_id
    add_index :login_logs, :email
    add_index :login_logs, :abnormal
    add_index :login_logs, %i[user_id created_at]
    add_foreign_key :login_logs, :users, on_delete: :nullify
  end
end
