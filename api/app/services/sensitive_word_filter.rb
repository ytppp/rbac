# 敏感词过滤：把命中的词替换成 ***。
# 词库很小，用 Rails.cache 缓存启用中的词，后台修改后由模型回调失效。
class SensitiveWordFilter
  REPLACEMENT = "***".freeze
  CACHE_TTL = 5.minutes

  class << self
    # 过滤普通文本
    def filter(text)
      return text if text.blank?

      words = enabled_words
      return text if words.empty?

      text.to_s.gsub(pattern(words), REPLACEMENT)
    end

    # 过滤内容的标题、正文与分段里的标题/正文；其它字段原样保留
    def filter_note_attributes(attributes)
      result = attributes.to_h.deep_dup

      result["title"] = filter(result["title"]) if result.key?("title")
      result["content"] = filter(result["content"]) if result.key?("content")
      result["sections"] = filter_sections(result["sections"]) if result.key?("sections")

      result
    end

    def filter_sections(sections)
      return sections unless sections.is_a?(Array)

      sections.map do |section|
        hash = section.respond_to?(:to_h) ? section.to_h : section
        next section unless hash.is_a?(Hash)

        hash = hash.deep_stringify_keys
        hash["title"] = filter(hash["title"]) if hash.key?("title")
        hash["content"] = filter(hash["content"]) if hash.key?("content")
        hash
      end
    end

    def enabled_words
      Rails.cache.fetch(SensitiveWord::CACHE_KEY, expires_in: CACHE_TTL) do
        SensitiveWord.enabled_words.pluck(:word)
      end
    end

    private

    def pattern(words)
      Regexp.new(words.map { |word| Regexp.escape(word) }.join("|"), Regexp::IGNORECASE)
    end
  end
end
