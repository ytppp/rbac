# 安全活动补充 detail_code：前端按语言渲染说明文案，detail 继续保留中文供后台排查
class AddDetailCodeToSecurityEvents < ActiveRecord::Migration[7.1]
  def change
    add_column :security_events, :detail_code, :string
  end
end
