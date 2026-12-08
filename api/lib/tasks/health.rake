# 依赖健康检查任务：给 cron / 容器编排调用，异常时写告警并返回非 0。
#   每 5 分钟执行一次（示例见 .env.production.example 的监控告警段落）：
#   docker compose -f docker-compose.prod.yml exec -T api bundle exec rake health:monitor
namespace :health do
  desc "检查数据库 / Redis / Sidekiq 队列，异常时告警并返回非 0"
  task monitor: :environment do
    result = HealthCheck.new.call
    puts JSON.pretty_generate(result)

    # 队列达到阈值一半时先发 warning，达到阈值由 /health 返回 503 触发 error 告警
    queue = result.dig(:metrics, :queue)
    if queue && result[:status] == "ok"
      near_limit = queue[:size] >= queue[:max_size] * 0.5 ||
                   queue[:latency_seconds] >= queue[:max_latency_seconds] * 0.5
      if near_limit
        AlertNotifier.notify_throttled(
          key: "queue-backlog-warning",
          period: 30.minutes,
          event: "queue_backlog",
          level: "warning",
          message: "Sidekiq 队列接近积压阈值",
          details: queue
        )
      end
    end

    failed = result[:checks].reject { |check| check[:ok] }
    next if failed.empty?

    failed.each do |check|
      AlertNotifier.notify(
        event: "health_check_failed",
        level: "error",
        message: "#{check[:name]} 异常：#{check[:detail]}",
        details: check
      )
    end
    exit 1
  end
end
