# 告警统一出口：始终写结构化日志，配置 ALERT_WEBHOOK_URL 时异步 POST 到外部告警服务。
# 外部服务失败只记日志，不影响业务请求；同一 key 在去重窗口内只发一次，避免刷屏。
class AlertNotifier
  class << self
    def notify(event:, message:, level: "warning", details: {})
      normalized = level.to_s == "error" ? "error" : "warning"
      Rails.logger.public_send(
        normalized == "error" ? :error : :warn,
        "[alert] level=#{normalized} event=#{event} #{message} #{details.compact.to_json}"
      )

      enqueue_webhook(event: event, message: message, level: normalized, details: details)
    end

    # 去重窗口内同一 key 只告警一次（慢请求 / 慢 SQL / 队列积压）
    def notify_throttled(key:, period: 5.minutes, **options)
      cache_key = "alert-throttle:#{key}"
      return if Rails.cache.exist?(cache_key)

      Rails.cache.write(cache_key, true, expires_in: period)
      notify(**options)
    rescue StandardError => e
      # 缓存不可用时宁可少发告警，也不能让告警逻辑影响业务请求
      Rails.logger.warn("[alert] 告警去重失败：#{e.class} #{e.message}")
    end

    private

    def enqueue_webhook(event:, message:, level:, details:)
      return if ENV["ALERT_WEBHOOK_URL"].blank?

      AlertWebhookJob.perform_later(
        event: event.to_s,
        level: level,
        message: message,
        details: details.deep_stringify_keys
      )
    rescue StandardError => e
      Rails.logger.warn("[alert] 告警入队失败：#{e.class} #{e.message}")
    end
  end
end
