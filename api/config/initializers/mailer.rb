# 邮件通道：配了 SMTP_ADDRESS 就走真实 SMTP，否则开发写到 tmp/mails、测试走内存
smtp_address = ENV["SMTP_ADDRESS"].presence

Rails.application.configure do
  if smtp_address
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.raise_delivery_errors = true

    smtp_settings = {
      address: smtp_address,
      port: ENV.fetch("SMTP_PORT", 587).to_i,
      domain: ENV.fetch("APP_HOST", "localhost"),
      enable_starttls_auto: ENV.fetch("SMTP_ENABLE_STARTTLS", "true") == "true"
    }
    # 本地 MailHog 之类的无认证服务把 SMTP_AUTHENTICATION 留空即可
    if ENV["SMTP_AUTHENTICATION"].present?
      smtp_settings[:user_name] = ENV["SMTP_USERNAME"]
      smtp_settings[:password] = ENV["SMTP_PASSWORD"]
      smtp_settings[:authentication] = ENV["SMTP_AUTHENTICATION"].to_sym
    end
    config.action_mailer.smtp_settings = smtp_settings
  elsif Rails.env.test?
    # 测试用 :test，邮件进 ActionMailer::Base.deliveries 而不是真的外发
    config.action_mailer.delivery_method = :test
  else
    config.action_mailer.delivery_method = :file
    config.action_mailer.file_settings = { location: Rails.root.join("tmp", "mails") }

    # 生产没配 SMTP 时不静默：邮件会落在容器 tmp/mails，启动日志里明确提示
    if Rails.env.production?
      Rails.logger.warn("[mailer] 未配置 SMTP_ADDRESS，邮件只会写入 tmp/mails，不会真正发出")
    end
  end
end
