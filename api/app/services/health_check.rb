# 依赖健康检查：数据库、Redis、Sidekiq 队列
# 供 /health 探活与运维脚本共用，阈值都能用环境变量覆盖
class HealthCheck
  Check = Struct.new(:name, :ok, :detail, keyword_init: true)

  # 队列积压阈值：条数与最早任务的等待秒数
  def initialize(queue_name: "default")
    @queue_name = queue_name
  end

  def call
    checks = [ database_check, redis_check, queue_check ].compact
    {
      status: checks.all?(&:ok) ? "ok" : "error",
      checks: checks.map { |check| { name: check.name, ok: check.ok, detail: check.detail } }
    }
  end

  private

  def database_check
    ActiveRecord::Base.connection.execute("SELECT 1")
    Check.new(name: "database", ok: true, detail: "connected")
  rescue StandardError => e
    Check.new(name: "database", ok: false, detail: e.class.name)
  end

  # 没配 Redis 时跳过（本地开发走进程内队列）
  def redis_check
    return nil if ENV["REDIS_URL"].blank?

    Sidekiq.redis { |conn| conn.ping }
    Check.new(name: "redis", ok: true, detail: "ping ok")
  rescue StandardError => e
    Check.new(name: "redis", ok: false, detail: e.class.name)
  end

  def queue_check
    return nil if ENV["REDIS_URL"].blank?

    # Sidekiq 的 Queue 等 API 只在 sidekiq/api 里定义，按需加载
    require "sidekiq/api"

    queue = Sidekiq::Queue.new(@queue_name)
    size = queue.size
    latency = queue.latency.to_f
    max_size = ENV.fetch("HEALTH_QUEUE_MAX", 1000).to_i
    max_latency = ENV.fetch("HEALTH_QUEUE_LATENCY_SECONDS", 300).to_i

    ok = size <= max_size && latency <= max_latency
    Check.new(
      name: "sidekiq_queue",
      ok: ok,
      detail: "queue=#{@queue_name} size=#{size}/#{max_size} latency=#{latency.round(1)}s/#{max_latency}s"
    )
  rescue StandardError => e
    Check.new(name: "sidekiq_queue", ok: false, detail: e.class.name)
  end
end
