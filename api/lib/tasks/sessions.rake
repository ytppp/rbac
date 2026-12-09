# 登录会话清理：建议 cron 每天执行一次（示例）：
#   docker compose exec -T api bundle exec rake sessions:cleanup
namespace :sessions do
  desc "清理已撤销与长期无活动的登录会话"
  task cleanup: :environment do
    result = UserSession.purge!
    puts "[sessions:cleanup] 已删除撤销会话 #{result[:revoked]} 条，无活动会话 #{result[:idle]} 条"
  end
end
