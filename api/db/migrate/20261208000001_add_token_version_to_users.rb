# JWT 即时吊销：用户表增加 token 版本号。
# 签发 token 时写入 ver，校验时与库里的 token_version 比对；
# 改密码 / 封禁等敏感操作递增版本号，已签发的旧 token 立即失效。
class AddTokenVersionToUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :users, :token_version, :integer, default: 0, null: false
  end
end
