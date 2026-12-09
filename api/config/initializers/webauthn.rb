# Passkey（WebAuthn）服务端配置：RP 信息与允许的来源。
# 生产环境务必把 WEBAUTHN_ORIGINS / WEBAUTHN_RP_ID 改成后台实际访问的域名，
# 否则浏览器会因来源不匹配拒绝调用。
WebAuthn.configure do |config|
  config.rp_name = ENV.fetch("WEBAUTHN_RP_NAME", "行迹")
  # rp_id 必须是允许来源域名的后缀（本地开发就是 localhost）
  config.rp_id = ENV.fetch("WEBAUTHN_RP_ID", "localhost")
  config.allowed_origins = ENV
    .fetch("WEBAUTHN_ORIGINS", "http://localhost:5173,http://127.0.0.1:5173")
    .split(",")
    .map(&:strip)
    .reject(&:blank?)
end
