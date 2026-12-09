# Passkey（WebAuthn）凭证：一个用户可绑定多个设备
class CreateWebauthnCredentials < ActiveRecord::Migration[7.1]
  def change
    create_table :webauthn_credentials do |t|
      t.references :user, null: false, foreign_key: true
      # 认证器生成的凭证 ID（Base64URL），登录时按它定位记录
      t.string :external_id, null: false
      # 认证器的公钥（Base64URL），只用于服务端校验签名
      t.text :public_key, null: false
      # 签名计数器：用来识别克隆的认证器
      t.bigint :sign_count, null: false, default: 0
      # 用户自定义的设备别名，便于在个人中心辨认
      t.string :nickname
      t.datetime :last_used_at
      t.timestamps
    end

    add_index :webauthn_credentials, :external_id, unique: true
    add_index :webauthn_credentials, %i[user_id created_at]
  end
end
