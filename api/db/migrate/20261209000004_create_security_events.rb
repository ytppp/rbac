# 账号安全活动流水：登录、改密、换邮箱、Passkey / 两步验证变更
class CreateSecurityEvents < ActiveRecord::Migration[7.1]
  def change
    create_table :security_events do |t|
      t.references :user, null: false, foreign_key: true
      # 事件类型，取值见 SecurityEvent::ACTIONS
      t.string :action, null: false
      # 补充说明：登录方式、邮箱变更前后、Passkey 设备名等
      t.string :detail
      t.string :ip
      t.timestamps
    end

    add_index :security_events, %i[user_id created_at]
  end
end
