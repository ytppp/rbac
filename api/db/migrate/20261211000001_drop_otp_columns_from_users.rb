# 两步验证改由 Passkey 承担，TOTP 相关字段不再使用，统一清理
class DropOtpColumnsFromUsers < ActiveRecord::Migration[7.1]
  def change
    change_table :users, bulk: true do |t|
      t.remove :otp_secret, type: :string
      t.remove :otp_enabled_at, type: :datetime
      t.remove :otp_last_used_at, type: :datetime
      t.remove :otp_recovery_codes, type: :text
    end
  end
end
