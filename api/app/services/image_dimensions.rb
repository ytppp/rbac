# 纯 Ruby 解析图片宽高，避免为素材库引入额外图像处理依赖。
# 支持 PNG / JPEG / WebP；解析失败返回 nil。
class ImageDimensions
  class << self
    def from_path(path)
      return nil if path.blank? || !File.file?(path)

      from_data(File.binread(path))
    rescue StandardError
      nil
    end

    def from_data(data)
      return nil if data.blank?

      if data.byteslice(0, 8)&.bytes == [ 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A ]
        png_size(data)
      elsif data.byteslice(0, 3)&.bytes == [ 0xFF, 0xD8, 0xFF ]
        jpeg_size(data)
      elsif data.byteslice(0, 4) == "RIFF" && data.byteslice(8, 4) == "WEBP"
        webp_size(data)
      end
    end

    private

    def png_size(data)
      return nil if data.bytesize < 24

      width, height = data.byteslice(16, 8).unpack("NN")
      [ width, height ] if width.to_i.positive? && height.to_i.positive?
    end

    def jpeg_size(data)
      offset = 2
      while offset + 1 < data.bytesize
        return nil unless data.getbyte(offset) == 0xFF

        marker = data.getbyte(offset + 1)
        offset += 2
        # 跳过 0xFF 填充字节
        while marker == 0xFF
          return nil if offset >= data.bytesize

          marker = data.getbyte(offset)
          offset += 1
        end

        # 扫描开始 / 无长度的标记，无法继续解析
        break if marker == 0xDA
        next if marker == 0x01 || marker.between?(0xD0, 0xD9)

        length = data.byteslice(offset, 2)&.unpack1("n").to_i
        return nil if length < 2

        # SOF0-SOF15，排除 DHT/JPG/DAC
        if marker.between?(0xC0, 0xCF) && ![ 0xC4, 0xC8, 0xCC ].include?(marker)
          height, width = data.byteslice(offset + 3, 4).unpack("nn")
          return [ width, height ] if width.to_i.positive? && height.to_i.positive?
        end

        offset += length
      end
      nil
    end

    def webp_size(data)
      format = data.byteslice(12, 4)
      case format
      when "VP8X"
        width = little_uint24(data.byteslice(24, 3)) + 1
        height = little_uint24(data.byteslice(27, 3)) + 1
        [ width, height ]
      when "VP8L"
        bits = data.byteslice(21, 4)&.unpack1("V").to_i
        [ (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1 ]
      when "VP8 "
        return nil if data.byteslice(23, 3)&.bytes != [ 0x9D, 0x01, 0x2A ]

        width, height = data.byteslice(26, 4)&.unpack("vv")
        [ width & 0x3FFF, height & 0x3FFF ] if width && height
      end
    end

    def little_uint24(bytes)
      return 0 if bytes.nil? || bytes.bytesize < 3

      bytes.getbyte(0) | (bytes.getbyte(1) << 8) | (bytes.getbyte(2) << 16)
    end
  end
end
