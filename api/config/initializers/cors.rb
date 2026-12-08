Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allowed_origins = ENV.fetch("CORS_ORIGINS", "").split(",").map(&:strip).reject(&:blank?)

  if allowed_origins.empty?
    if Rails.env.production?
      # 生产必须显式配置白名单；同域部署（nginx 反代 /api）本身不需要跨域，
      # 这里只提示不阻断，避免误配导致整站不可用
      Rails.logger.warn("[cors] 未配置 CORS_ORIGINS：浏览器跨域请求（前后端不同域名）将被拒绝")
    else
      # 本地开发默认放开后台（5173）与社区端（3001）
      allowed_origins = %w[http://localhost:5173 http://localhost:3001]
    end
  end

  allow do
    origins(*allowed_origins)

    resource "*",
             headers: :any,
             expose: %w[Authorization],
             methods: %i[get post put patch delete options head],
             max_age: 86_400
  end
end
