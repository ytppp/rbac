# 把 public/uploads 下的历史图片迁移到对象存储，并把数据库里的本地地址替换成 S3 / CDN 地址。
#
# 默认演练（dry_run: true）：只统计文件数量，不上传、不写库。
# 真正执行时：
#   1. 按「相对 uploads 的路径」作为 key 上传，保持与现有存储结构一致；
#   2. 依次替换 media_assets / users / notes 中所有 /uploads/<key> 形式的地址；
#   3. 单个文件失败只记日志，不中断其余文件，失败数由调用方决定是否告警。
class LocalUploadsMigrator
  Report = Struct.new(:scanned, :uploaded, :failed, :updated, keyword_init: true)

  def initialize(dry_run: true, source_root: Rails.root.join("public", "uploads"), uploader: nil, logger: Rails.logger)
    @dry_run = dry_run
    @source_root = Pathname(source_root)
    @uploader = uploader || ->(path, key) { UploadStorage.upload_path(path, key: key) }
    @logger = logger
  end

  def call
    report = Report.new(scanned: 0, uploaded: 0, failed: 0, updated: 0)
    mapping = {}

    image_files.each do |path|
      report.scanned += 1
      key = key_for_path(path)

      # 演练只统计，不触碰远端对象存储
      if @dry_run
        mapping[key] = UploadStorage.public_url(key)
        report.uploaded += 1
        next
      end

      begin
        mapping[key] = @uploader.call(path, key)
        report.uploaded += 1
      rescue StandardError => e
        report.failed += 1
        @logger.warn("[uploads:migrate] 上传失败 #{key}：#{e.message}")
      end
    end

    report.updated = replace_references(mapping) unless @dry_run
    report
  end

  private

  def image_files
    return [] unless @source_root.directory?

    Dir.glob(@source_root.join("**", "*")).select do |path|
      File.file?(path) && UploadStorage::MIME_TYPES.key?(File.extname(path).delete(".").downcase)
    end.sort
  end

  # key 就是相对 uploads 的路径，与 UploadStorage 的存储结构保持一致
  def key_for_path(path)
    Pathname(path).relative_path_from(@source_root).to_s.tr("\\", "/")
  end

  # 只替换 /uploads/<key> 形式的历史地址，避免误伤外链
  def rewrite(value, mapping)
    return value unless value.is_a?(String)
    return value unless value.include?("/uploads/")

    value.gsub(%r{(https?://[^\s"'()<>]+)/uploads/([\w./-]+)}) do
      prefix = Regexp.last_match(1)
      key = Regexp.last_match(2)
      mapping[key] || "#{prefix}/uploads/#{key}"
    end
  end

  def rewrite_json(value, mapping)
    case value
    when String then rewrite(value, mapping)
    when Array then value.map { |item| rewrite_json(item, mapping) }
    when Hash then value.transform_values { |item| rewrite_json(item, mapping) }
    else value
    end
  end

  def replace_references(mapping)
    return 0 if mapping.empty?

    updated = 0

    MediaAsset.find_each do |asset|
      key = key_from_local_url(asset.url)
      next unless key && mapping[key]

      asset.update!(url: mapping[key], storage_key: key)
      updated += 1
    end

    User.where("avatar_url LIKE ?", "%/uploads/%").find_each do |user|
      new_url = rewrite(user.avatar_url, mapping)
      next if new_url == user.avatar_url

      user.update!(avatar_url: new_url)
      updated += 1
    end

    Note.where(
      "cover_url LIKE :pattern OR content LIKE :pattern OR sections::text LIKE :pattern",
      pattern: "%/uploads/%"
    ).find_each do |note|
      changes = {}
      cover = rewrite(note.cover_url, mapping)
      changes[:cover_url] = cover if cover != note.cover_url
      content = rewrite(note.content, mapping)
      changes[:content] = content if content != note.content
      sections = rewrite_json(note.sections, mapping)
      changes[:sections] = sections if sections != note.sections
      next if changes.empty?

      note.update!(changes)
      updated += 1
    end

    updated
  end

  def key_from_local_url(url)
    path = url.to_s
    index = path.index("/uploads/")
    return nil if index.nil?

    path[(index + "/uploads/".length)..].to_s.split(/[?#]/).first.presence
  end
end
