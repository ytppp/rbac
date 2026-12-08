# 内容素材：详情页图片上传 + 素材库列表 / 删除。
# 图片落盘在 public/uploads/notes，元数据登记在 media_assets，便于统计与引用保护。
module Api
  module V1
    module Admin
      class NoteImagesController < Api::V1::BaseController
        MAX_SIZE = 5.megabytes
        # 只识别上传时生成的安全文件名，避免目录穿越
        SAFE_NAME = /\A[\w.-]+\.(?:png|jpg|webp)\z/i

        # GET /api/v1/admin/note_images —— 素材库列表
        def index
          authorize!("content:media:list")

          scope = MediaAsset.search(params[:keyword])
          scope = scope.unused if params[:usage].to_s == "unused"
          paginated = paginate(scope.recent)

          render json: {
            items: paginated.map { |asset| asset_json(asset) },
            stats: storage_stats,
            meta: pagination_meta(paginated)
          }
        end

        # POST /api/v1/admin/note_images
        def create
          # 新增 / 编辑内容，或素材库上传，都需要能上传图片
          authorize_any!("content:note:create", "content:note:update", "content:media:list")

          file = params[:file]
          raise ActionController::ParameterMissing, :file if file.blank?
          return render_error(:unprocessable_content, "图片大小不能超过 5MB") if file.size > MAX_SIZE

          extension = UploadStorage.image_extension(file)
          return render_error(:unprocessable_content, "仅支持 PNG / JPEG / WebP 图片") if extension.nil?

          # 落盘前读取尺寸，store 会消费文件流
          dimensions = ImageDimensions.from_path(source_path(file))
          url = UploadStorage.store(file, extension: extension, scope: "notes")
          name = url.split("/").last

          MediaAsset.create!(
            url: url,
            storage_key: "notes/#{name}",
            filename: original_filename(file).presence || name,
            content_type: UploadStorage::MIME_TYPES.fetch(extension),
            byte_size: file.size,
            width: dimensions&.first,
            height: dimensions&.last,
            scope: "notes",
            uploader: current_user
          )

          render json: { url: url }, status: :created
        end

        # POST /api/v1/admin/note_images/presign —— 申请直传地址
        # 本地存储模式没有直传能力，返回 enabled=false，前端回退到服务端中转上传。
        def presign
          authorize_any!("content:note:create", "content:note:update", "content:media:list")
          return render json: { enabled: false } unless UploadStorage.s3?

          content_type = params[:content_type].to_s
          return render_error(:unprocessable_content, "仅支持 PNG / JPEG / WebP 图片") unless UploadStorage::MIME_TYPES.value?(content_type)

          byte_size = params[:byte_size].to_i
          return render_error(:unprocessable_content, "图片大小不能超过 5MB") if byte_size <= 0 || byte_size > MAX_SIZE

          extension = UploadStorage::MIME_TYPES.key(content_type)
          key = "notes/#{SecureRandom.uuid}.#{extension}"
          result = UploadStorage.presign_put(key: key, content_type: content_type)

          render json: {
            enabled: true,
            upload_url: result[:upload_url],
            headers: result[:headers],
            public_url: UploadStorage.public_url(key),
            expires_in: UploadStorage::PRESIGN_EXPIRES_IN
          }
        end

        # POST /api/v1/admin/note_images/confirm —— 直传完成后登记素材
        # 以对象存储里的真实元数据为准（类型 / 大小），避免只凭前端声明写库。
        def confirm
          authorize_any!("content:note:create", "content:note:update", "content:media:list")

          url = params[:url].to_s
          key = UploadStorage.s3? ? UploadStorage.key_from_url(url) : nil
          return render_error(:unprocessable_content, "图片地址不合法") if key.blank? || !key.start_with?("notes/")

          object = UploadStorage.head(url)
          return render_error(:unprocessable_content, "图片尚未上传完成，请重试") if object.nil?

          object_size = object.content_length.to_i
          if object_size > MAX_SIZE
            UploadStorage.delete(url)
            return render_error(:unprocessable_content, "图片大小不能超过 5MB")
          end

          unless UploadStorage::MIME_TYPES.value?(object.content_type.to_s)
            UploadStorage.delete(url)
            return render_error(:unprocessable_content, "仅支持 PNG / JPEG / WebP 图片")
          end

          asset = MediaAsset.find_or_initialize_by(url: url)
          asset.assign_attributes(
            storage_key: key,
            filename: params[:filename].presence || File.basename(key),
            content_type: object.content_type,
            byte_size: object_size,
            width: params[:width].presence&.to_i,
            height: params[:height].presence&.to_i,
            scope: "notes",
            uploader: current_user
          )
          asset.save!

          render json: { id: asset.id, url: asset.url }, status: :created
        end

        # DELETE /api/v1/admin/note_images?id=... 或 ?url=... —— 删除素材
        def destroy
          authorize!("content:media:delete")

          asset = find_asset!
          references = asset.reference_count
          if references.positive?
            return render_error(
              :unprocessable_content,
              "图片正在被 #{references} 条内容引用，无法删除；请先替换这些内容中的图片"
            )
          end

          remove_asset(asset)
          render json: { message: "删除成功" }
        end

        # DELETE /api/v1/admin/note_images/batch —— 批量删除，跳过被引用项
        def batch
          authorize!("content:media:delete")

          ids = Array(params[:ids]).map(&:to_i).uniq
          raise ActionController::ParameterMissing, :ids if ids.empty?

          processed = 0
          skipped = 0
          errors = []

          MediaAsset.where(id: ids).find_each do |asset|
            references = asset.reference_count
            if references.positive?
              skipped += 1
              errors << { id: asset.id, name: asset.filename, message: "被 #{references} 条内容引用" }
              next
            end

            remove_asset(asset)
            processed += 1
          end

          render json: { processed: processed, skipped: skipped, errors: errors }
        end

        private

        def find_asset!
          asset = if params[:id].present?
            MediaAsset.find_by(id: params[:id])
          else
            MediaAsset.find_by(url: params[:url].to_s)
          end

          raise ActiveRecord::RecordNotFound, "图片不存在" if asset.nil?

          asset
        end

        def remove_asset(asset)
          UploadStorage.delete(asset.url)
          asset.destroy!
        end

        def asset_json(asset)
          {
            id: asset.id,
            name: asset.filename.presence || asset.url.split("/").last,
            url: asset.url,
            size: asset.byte_size,
            width: asset.width,
            height: asset.height,
            references: asset.reference_count,
            uploader: asset.uploader&.name,
            created_at: asset.created_at.iso8601
          }
        end

        def storage_stats
          unused = MediaAsset.unused
          {
            total_count: MediaAsset.count,
            total_size: MediaAsset.sum(:byte_size).to_i,
            unused_count: unused.count,
            unused_size: unused.sum(:byte_size).to_i
          }
        end

        def source_path(file)
          file.respond_to?(:tempfile) ? file.tempfile.path : file.path
        end

        def original_filename(file)
          file.respond_to?(:original_filename) ? file.original_filename.to_s : ""
        end
      end
    end
  end
end
