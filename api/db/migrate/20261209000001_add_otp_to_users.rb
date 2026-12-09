# 两步验证（TOTP）：密钥、启用时间、最近使用时间与恢复码摘要
class AddOtpToUsers < ActiveRecord::Migration[7.1]
  def change
    # TOTP 密钥（Base32），未启用前只是「待确认」的临时密钥
    add_column :users, :otp_secret, :string
    # 为空表示没启用；有值表示已确认启用
    add_column :users, :otp_enabled_at, :datetime
    # 最近一次成功使用动态码的时间，用于拒绝同一验证码重放
    add_column :users, :otp_last_used_at, :datetime
    # JSON 数组，存恢复码的 BCrypt 摘要；明文只在生成时返回一次
    add_column :users, :otp_recovery_codes, :text
  end
end
