class CreateAdminAuditLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :admin_audit_logs do |t|
      # 操作人；账号被删除后置空，日志本身保留
      t.bigint :user_id
      # 动作码，如 create / update / delete / approve
      t.string :action, null: false
      # 目标对象类型（模型类名）与主键
      t.string :target_type, null: false
      t.bigint :target_id
      # 人话标识：用户邮箱、内容标题、角色名等
      t.string :target_label
      # { before: {...}, after: {...} }，不记录密码等敏感字段
      t.jsonb :changeset, default: {}, null: false
      t.string :ip

      t.timestamps
    end

    add_index :admin_audit_logs, :user_id
    add_index :admin_audit_logs, [ :target_type, :target_id ]
    add_index :admin_audit_logs, :created_at
    add_foreign_key :admin_audit_logs, :users, on_delete: :nullify
  end
end
