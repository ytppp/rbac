# refresh token 轮换：会话记住当前有效 refresh 票据的指纹，
# 每次续期换新指纹，旧票据被再次使用时即可识别为泄露
class AddRefreshTokenDigestToUserSessions < ActiveRecord::Migration[7.1]
  def change
    add_column :user_sessions, :refresh_token_digest, :string
  end
end
