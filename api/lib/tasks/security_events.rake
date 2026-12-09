# 安全活动流水清理：建议与会话清理一起放进每日 cron
#   docker compose exec -T api bundle exec rake security_events:cleanup
namespace :security_events do
  desc "清理超过保留期（90 天）的安全活动流水"
  task cleanup: :environment do
    count = SecurityEvent.purge!
    puts "[security_events:cleanup] 已删除安全活动 #{count} 条"
  end
end
