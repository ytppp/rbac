# 登录日志关联设备会话：后台看到异常登录后可以直接定位并下线对应设备
class AddSidToLoginLogs < ActiveRecord::Migration[7.1]
  def change
    add_column :login_logs, :sid, :string
    add_index :login_logs, :sid
  end
end
