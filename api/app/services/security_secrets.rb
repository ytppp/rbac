# 生产启动前的密钥兜底：核心签名密钥为空、仍是模板占位值或长度不足时拒绝启动，
# 否则会带着可预测的密钥签发 JWT，任何人都能伪造登录态。
class SecuritySecrets
  REQUIRED_KEYS = %w[SECRET_KEY_BASE JWT_SECRET].freeze
  # 模板里的占位值，运维忘记替换时会被这里拦住
  PLACEHOLDERS = ["", "please-change-me"].freeze
  # 32 字节（64 位十六进制）足够，低于这个长度说明不是随机生成的
  MIN_LENGTH = 32

  def self.validate!(env = ENV)
    REQUIRED_KEYS.each do |name|
      value = env[name].to_s

      raise placeholder_error(name) if PLACEHOLDERS.include?(value)
      raise length_error(name) if value.length < MIN_LENGTH
    end

    true
  end

  def self.placeholder_error(name)
    "#{name} 未配置或仍为示例值，生产环境拒绝启动（生成命令：openssl rand -hex 64）"
  end
  private_class_method :placeholder_error

  def self.length_error(name)
    "#{name} 长度不足 #{MIN_LENGTH} 位，疑似非随机密钥，生产环境拒绝启动"
  end
  private_class_method :length_error
end
