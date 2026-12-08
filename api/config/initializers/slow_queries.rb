# 慢 SQL 分级日志：生产默认 200ms 起记，开发 / 测试默认 1s，避免本地日志被噪音淹没。
# 超过临界阈值时额外触发一次告警，同一 SQL 5 分钟内去重。
threshold_ms = ENV.fetch("SLOW_SQL_MS", Rails.env.production? ? 200 : 1000).to_i
critical_ms = ENV.fetch("SLOW_SQL_CRITICAL_MS", threshold_ms * 5).to_i

ActiveSupport::Notifications.subscribe("sql.active_record") do |*_args, payload|
  # 跳过快取缓存、schema 探测与事务控制语句
  next if payload[:cached]
  next if %w[SCHEMA TRANSACTION].include?(payload[:name])

  duration_ms = payload[:duration].to_f
  next if duration_ms < threshold_ms

  sql = payload[:sql].to_s.gsub(/\s+/, " ").strip.truncate(500)
  Rails.logger.public_send(
    duration_ms >= critical_ms ? :error : :warn,
    "[slow-sql] duration=#{duration_ms.round(1)}ms name=#{payload[:name]} sql=#{sql}"
  )

  next unless duration_ms >= critical_ms

  AlertNotifier.notify_throttled(
    key: "slow-sql:#{sql[0, 80]}",
    event: "slow_sql",
    level: "error",
    message: "慢 SQL 超过临界阈值",
    details: { duration_ms: duration_ms.round(1), sql: sql }
  )
end
