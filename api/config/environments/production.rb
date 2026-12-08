# IPAddr 用来判断请求是否来自内网（容器网桥 / 私网），force_ssl 放行需要
require "ipaddr"

Rails.application.configure do
  config.cache_classes = true
  config.eager_load = true

  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true

  # 缓存走 Redis：限流计数（Rack::Attack / throttle!）与页面缓存要跨进程、跨重启一致。
  # 没配 REDIS_URL 时退回进程内存，仅够单进程使用。
  # 注意：Rails 7.1 内置连接池的调用方式与 connection_pool 3.x 不兼容（Sidekiq 8 又强制 3.x），
  # 所以这里自建连接池，并用 pool: false 让 Rails 跳过内置池。
  if ENV["REDIS_URL"].present?
    require "connection_pool"
    require "redis"

    cache_pool = ConnectionPool.new(
      size: ENV.fetch("RAILS_MAX_THREADS", 5).to_i + 1,
      timeout: 1
    ) { Redis.new(url: ENV["REDIS_URL"], connect_timeout: 1, read_timeout: 1, write_timeout: 1) }

    config.cache_store = :redis_cache_store, {
      pool: false,
      redis: cache_pool,
      namespace: "tracemark:cache",
      expires_in: 1.day
    }
  else
    config.cache_store = :memory_store
  end

  # public/uploads 由 nginx 反代 /uploads 交给 Rails 返回，默认开启；
  # 图片切到 CDN 或独立静态服务后可显式设置 RAILS_SERVE_STATIC_FILES=false 关掉
  config.public_file_server.enabled = ENV.fetch("RAILS_SERVE_STATIC_FILES", "true") == "true"

  config.action_mailer.perform_caching = false
  config.action_mailer.default_url_options = { host: ENV.fetch("APP_HOST", "localhost") }

  config.i18n.fallbacks = true
  config.active_support.report_deprecations = false

  config.active_record.dump_schema_after_migration = false

  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  # request_id 统一由 lograge 的 JSON 字段输出；这里不再用 tag 前缀，避免破坏单行 JSON
  config.logger = ActiveSupport::Logger.new($stdout)
    .tap { |logger| logger.formatter = Logger::Formatter.new }

  # 强制 https 跳转：TLS 在宿主机 nginx 终止，这里只负责把公网明文请求 302 到 https。
  # ActionDispatch::SSL 默认不放行任何请求（ssl_options 为空时 exclude 恒为 false），
  # 而容器内网调用（社区端 SSR -> http://api:3000）与探活都是明文 HTTP，
  # 不排除会把它们跳到 https://api:3000（容器间没有 TLS），SSR 直接失败。
  if ENV["FORCE_SSL"].present?
    config.force_ssl = true
    internal_ranges = %w[10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 fc00::/7 ::1/128]
                      .map { |cidr| IPAddr.new(cidr) }
    config.ssl_options = {
      redirect: {
        exclude: lambda do |request|
          request.local? || begin
            remote = IPAddr.new(request.remote_ip.to_s)
            internal_ranges.any? { |range| range.include?(remote) }
          rescue IPAddr::InvalidAddressError
            false
          end
        end
      }
    }
  end
end
