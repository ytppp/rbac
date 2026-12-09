# 登录设备会话：每次登录落一条记录，JWT 里带上 sid，实现单设备下线
class CreateUserSessions < ActiveRecord::Migration[7.1]
  def change
    create_table :user_sessions do |t|
      t.references :user, null: false, foreign_key: true
      # 会话标识，同时写进 access / refresh token 的 sid claim
      t.string :sid, null: false
      t.string :ip
      t.string :user_agent
      # 最近活跃时间：由接口请求按分钟节流刷新
      t.datetime :last_seen_at
      # 非空表示已下线（主动退出 / 被其他设备下线 / 改密吊销）
      t.datetime :revoked_at
      t.timestamps
    end

    add_index :user_sessions, :sid, unique: true
    add_index :user_sessions, %i[user_id revoked_at]
  end
end
