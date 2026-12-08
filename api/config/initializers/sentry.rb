# 错误上报：没配 SENTRY_DSN 时完全不外发，本地开发无感
Sentry.init do |config|
  config.dsn = ENV["SENTRY_DSN"]
  config.environment = ENV.fetch("RAILS_ENV", "development")
  # 发版用镜像 tag 区分，便于定位是哪个版本引入的错误
  config.release = ENV["IMAGE_TAG"].presence || ENV["GIT_SHA"].presence
  # 标题、邮箱等内容属于用户数据，默认不上报
  config.send_default_pii = false
  # 性能采样默认关闭，需要链路追踪时用 SENTRY_TRACES_SAMPLE_RATE 打开
  config.traces_sample_rate = ENV.fetch("SENTRY_TRACES_SAMPLE_RATE", "0").to_f
  # 只在这些环境上报，避免本地/CI 噪声
  config.enabled_environments = %w[production staging]
  # Sidekiq 任务异常一并上报
  config.breadcrumbs_logger = [ :active_support_logger ]
end
