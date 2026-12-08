# 容器健康检查：验证数据库、Redis 与 Sidekiq 队列，不做鉴权。
# 任一依赖异常返回 503，交给 docker healthcheck / Uptime 告警。
class HealthController < ActionController::API
  def show
    result = HealthCheck.new.call
    render json: result, status: result[:status] == "ok" ? :ok : :service_unavailable
  end
end
