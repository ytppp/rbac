# 慢请求分级日志：超过 SLOW_REQUEST_MS 打 warn，超过 SLOW_REQUEST_CRITICAL_MS 升级 error 并告警。
# 同一控制器动作 5 分钟内只告警一次，避免故障期间刷屏。
warn_ms = ENV.fetch("SLOW_REQUEST_MS", 500).to_i
critical_ms = ENV.fetch("SLOW_REQUEST_CRITICAL_MS", 2000).to_i

ActiveSupport::Notifications.subscribe("process_action.action_controller") do |*_args, payload|
  duration_ms = payload[:duration].to_f
  next if duration_ms < warn_ms

  level = duration_ms >= critical_ms ? :error : :warn
  Rails.logger.public_send(
    level,
    "[slow-request] #{payload[:method]} #{payload[:path]} " \
    "status=#{payload[:status]} duration=#{duration_ms.round}ms db=#{payload[:db_runtime].to_f.round}ms"
  )

  next unless duration_ms >= critical_ms

  AlertNotifier.notify_throttled(
    key: "slow-request:#{payload[:controller]}##{payload[:action]}",
    event: "slow_request",
    level: "error",
    message: "慢请求超过临界阈值",
    details: {
      method: payload[:method],
      path: payload[:path],
      status: payload[:status],
      duration_ms: duration_ms.round,
      db_ms: payload[:db_runtime].to_f.round
    }
  )
end
