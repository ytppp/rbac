# 封禁 / 禁言：记录原因与到期时间，到期由 UserBanExpiryJob 自动解禁。
class AddBanFieldsToUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :users, :ban_reason, :string
    add_column :users, :banned_until, :datetime
    add_column :users, :mute_reason, :string
    add_column :users, :muted_until, :datetime
    add_index :users, :banned_until
    add_index :users, :muted_until
  end
end
