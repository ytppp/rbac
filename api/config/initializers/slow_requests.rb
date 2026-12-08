# 慢请求日志：超过阈值的请求单独打 warn，便于在日志里筛选、接日志告警
ActiveSupport::Notifications.subscribe("process_action.action_controller") do |*_args, payload|
  threshold_ms = ENV.fetch("SLOW_REQUEST_MS", 500).to_i
  duration_ms = payload[:duration].to_f
  next if duration_ms < threshold_ms

  Rails.logger.warn(
    "[slow-request] #{payload[:method]} #{payload[:path]} " \
    "status=#{payload[:status]} duration=#{duration_ms.round}ms db=#{payload[:db_runtime].to_f.round}ms"
  )
end
