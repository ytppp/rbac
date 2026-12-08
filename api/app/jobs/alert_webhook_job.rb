require "net/http"

# 外部告警推送：把告警以 JSON POST 到 ALERT_WEBHOOK_URL（钉钉 / Slack / 自建网关均可）。
# 走后台队列，避免慢请求链路被外部服务拖住。
class AlertWebhookJob < ApplicationJob
  queue_as :default

  def perform(event:, message:, level: "warning", details: {})
    url = ENV["ALERT_WEBHOOK_URL"].to_s
    return if url.blank?

    uri = URI.parse(url)
    request = Net::HTTP::Post.new(uri.request_uri.presence || "/", "Content-Type" => "application/json")
    request.body = {
      event: event,
      level: level,
      message: message,
      details: details,
      env: Rails.env,
      host: ENV["APP_HOST"],
      time: Time.current.iso8601
    }.to_json

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 3
    http.read_timeout = 3
    response = http.request(request)

    Rails.logger.warn("[alert] webhook 返回 #{response.code}") unless response.is_a?(Net::HTTPSuccess)
  end
end
