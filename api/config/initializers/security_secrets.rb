# 生产环境启动自检：密钥不合格时让容器直接启动失败，避免带病上线。
# 放在 after_initialize 里，确保 Zeitwerk 已完成加载。
Rails.application.config.after_initialize do
  SecuritySecrets.validate! if Rails.env.production?
end
