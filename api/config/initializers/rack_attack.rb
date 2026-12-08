# 请求级限流与防撞库
#
# 分工：
#   - 控制器里的 throttle! 负责单接口的精细限流（登录 15 次/分 等），返回本地化提示
#   - 这里按 IP / 账号维度兜底，覆盖没有单独限流的接口，并拦截撞库
#
# 缓存与控制器共用 Rails.cache；多实例部署前需要换成 Redis（阶段 1.1），
# 否则每个实例各算各的计数。
class Rack::Attack
  cache.store = Rails.cache

  # 测试环境关闭，避免用例之间互相影响计数
  self.enabled = !Rails.env.test?

  # JSON 请求体里取字段：Rack 只解析表单，JSON 需要自己读一次再回退指针
  def self.body_param(req, key)
    return nil unless req.media_type == "application/json"

    raw = req.body.read
    req.body.rewind
    JSON.parse(raw)[key]
  rescue JSON::ParserError
    nil
  end

  # 同一 IP 每分钟最多 30 次登录（控制器按 15 次拦，这里是更外层的保险）
  throttle("auth/login/ip", limit: 30, period: 1.minute) do |req|
    req.ip if req.post? && req.path == "/api/v1/auth/login"
  end

  # 同一邮箱每分钟最多 10 次登录尝试，防止针对单个账号的撞库
  throttle("auth/login/email", limit: 10, period: 1.minute) do |req|
    next unless req.post? && req.path == "/api/v1/auth/login"

    email = Rack::Attack.body_param(req, "email").to_s.strip.downcase
    "login:#{email}" if email.present?
  end

  # 注册、找回密码按 IP 限流
  throttle("auth/register/ip", limit: 5, period: 10.minutes) do |req|
    req.ip if req.post? && req.path == "/api/v1/auth/register"
  end

  throttle("auth/password/ip", limit: 10, period: 10.minutes) do |req|
    req.ip if req.post? && req.path.start_with?("/api/v1/auth/password/")
  end

  # 全站兜底：同一 IP 每分钟最多 600 次请求
  throttle("api/ip", limit: 600, period: 1.minute) do |req|
    req.ip if req.path.start_with?("/api/")
  end

  # 撞库防护：同一 IP 15 分钟内失败 20 次，直接拦截（冷却 15 分钟后自动恢复）
  blocklist("auth/login/brute_force") do |req|
    if req.post? && req.path == "/api/v1/auth/login"
      LoginLog.failed
              .where(ip: req.ip)
              .where("created_at >= ?", 15.minutes.ago)
              .count >= 20
    end
  end

  # 限流命中：返回和业务一致的 JSON 结构，并带上 Retry-After
  self.throttled_responder = lambda do |request|
    match_data = request.env["rack.attack.match_data"] || {}
    headers = {
      "Content-Type" => "application/json; charset=utf-8",
      "Retry-After" => (match_data[:period] || 60).to_s
    }
    [ 429, headers, [ { error: "请求过于频繁，请稍后再试" }.to_json ] ]
  end

  # 黑名单命中（撞库）
  self.blocklisted_responder = lambda do |_request|
    headers = { "Content-Type" => "application/json; charset=utf-8" }
    [ 403, headers, [ { error: "操作过于频繁，请稍后再试" }.to_json ] ]
  end
end
