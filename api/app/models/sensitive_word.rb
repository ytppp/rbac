# 敏感词库。命中后由 SensitiveWordFilter 统一替换为 ***。
class SensitiveWord < ApplicationRecord
  CACHE_KEY = "sensitive_words/enabled".freeze

  validates :word, presence: true, length: { maximum: 30 }, uniqueness: { case_sensitive: false }

  scope :enabled_words, -> { where(enabled: true) }

  # 词库变更后立即失效缓存，后台改完马上生效
  after_commit :clear_cache

  def self.clear_cache
    Rails.cache.delete(CACHE_KEY)
  end

  private

  def clear_cache
    self.class.clear_cache
  end
end
