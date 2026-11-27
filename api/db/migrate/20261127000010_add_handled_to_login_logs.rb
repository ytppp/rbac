# 异常登录的「已处理」标记：后台确认排查后清掉待办角标
class AddHandledToLoginLogs < ActiveRecord::Migration[7.1]
  def change
    add_column :login_logs, :handled_at, :datetime
    add_column :login_logs, :handled_by_id, :bigint
    add_index :login_logs, %i[abnormal handled_at]
  end
end
