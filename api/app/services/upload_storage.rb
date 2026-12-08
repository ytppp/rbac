# 图片存储：本地开发写 public/uploads；上线通过 UPLOAD_DRIVER=s3 切到对象存储 + CDN。
#
# 本地（默认）：
#   UPLOAD_DRIVER=local
#   PUBLIC_UPLOAD_BASE=http://localhost:3000   # 对外访问前缀，可换成 CDN 域名
# 上线：
#   UPLOAD_DRIVER=s3
#   S3_BUCKET / S3_REGION / S3_PUBLIC_BASE      # 必填
#   S3_ENDPOINT                                 # 非 AWS（R2/OSS/MinIO）时填
#   S3_ACL                                      # 存储桶不支持 ACL 时留空
#   AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY   # 未配则走实例角色（EC2/ECS）
class UploadStorage
  # 只接受这三种图片格式，后缀由文件头决定，不信任客户端传的 content-type
  MIME_TYPES = { "png" => "image/png", "jpg" => "image/jpeg", "webp" => "image/webp" }.freeze

  # 文件名是 uuid，内容不会变，可以让 CDN/浏览器长期缓存
  CACHE_CONTROL = "public, max-age=31536000, immutable".freeze

  class << self
    # 读取文件头判断真实类型，返回扩展名；不是受支持的图片返回 nil
    def image_extension(io)
      head = io.read(12).to_s.b
      io.rewind

      bytes = head.bytes
      return "png" if bytes[0, 8] == [ 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A ]
      return "jpg" if bytes[0, 3] == [ 0xFF, 0xD8, 0xFF ]
      return "webp" if head[0, 4] == "RIFF" && head[8, 4] == "WEBP"

      nil
    end

    # 落盘并返回可访问地址
    def store(file, extension:, scope:)
      filename = "#{SecureRandom.uuid}.#{extension}"
      driver == "s3" ? store_to_s3(file, filename, extension: extension, scope: scope) : store_local(file, filename, scope: scope)
    end

    # 删除旧文件：本地直接删；S3 按对象 key 删除（失败只记日志，不影响主流程）
    def delete(url)
      return if url.blank?

      driver == "s3" ? delete_from_s3(url) : delete_local(url)
    rescue StandardError => e
      Rails.logger.warn("[UploadStorage] 删除文件失败：#{e.message}")
    end

    def driver
      ENV.fetch("UPLOAD_DRIVER", "local")
    end

    def public_base
      ENV.fetch("PUBLIC_UPLOAD_BASE", ENV.fetch("PUBLIC_API_ORIGIN", "http://localhost:3000")).sub(%r{/+\z}, "")
    end

    private

    def store_local(file, filename, scope:)
      dir = Rails.root.join("public", "uploads", scope)
      FileUtils.mkdir_p(dir)
      File.binwrite(dir.join(filename), file.read)
      "#{public_base}/uploads/#{scope}/#{filename}"
    end

    def delete_local(url)
      relative = url.to_s.sub(%r{\A#{Regexp.escape(public_base)}/?}, "")
      path = Rails.root.join("public", relative)
      File.delete(path) if File.exist?(path)
    end

    # 对象在桶里的 key 就是 URL 去掉公开前缀后的部分
    def store_to_s3(file, filename, extension:, scope:)
      key = "#{scope}/#{filename}"
      params = {
        bucket: ENV.fetch("S3_BUCKET"),
        key: key,
        body: file.read,
        # 显式指定类型，避免浏览器按 octet-stream 下载
        content_type: MIME_TYPES.fetch(extension),
        cache_control: CACHE_CONTROL
      }
      # 部分对象存储（R2/OSS）不支持 ACL，留空就不传
      params[:acl] = ENV["S3_ACL"] if ENV["S3_ACL"].present?

      s3_client.put_object(**params)
      "#{s3_public_base}/#{key}"
    end

    def delete_from_s3(url)
      key = url.to_s.sub(%r{\A#{Regexp.escape(s3_public_base)}/?}, "")
      # 不是本站桶里的地址就跳过，避免误删
      return if key.blank? || key.match?(%r{\Ahttps?://})

      s3_client.delete_object(bucket: ENV.fetch("S3_BUCKET"), key: key)
    end

    def s3_client
      @s3_client ||= begin
        require "aws-sdk-s3"

        options = { region: ENV.fetch("S3_REGION", "ap-east-1") }
        options[:endpoint] = ENV["S3_ENDPOINT"] if ENV["S3_ENDPOINT"].present?
        options[:force_path_style] = ENV["S3_FORCE_PATH_STYLE"] == "true"
        Aws::S3::Client.new(**options)
      end
    end

    # 公开访问域名：优先 CDN，其次按 AWS 默认域名拼
    def s3_public_base
      base = ENV["S3_PUBLIC_BASE"].presence ||
             "https://#{ENV.fetch('S3_BUCKET')}.s3.#{ENV.fetch('S3_REGION', 'ap-east-1')}.amazonaws.com"
      base.sub(%r{/+\z}, "")
    end
  end
end
