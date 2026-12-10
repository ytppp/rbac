module Api
  module V1
    # 内容标签：app 端公开读取（热门标签云、标签筛选）
    class TagsController < BaseController
      skip_before_action :authenticate_user!, only: %i[index]

      # GET /api/v1/tags
      # 只返回有已发布内容的标签；计数也只算已发布，避免标签页显示 0 条
      def index
        tags = Tag.with_published_notes.sorted.limit(30)
        counts = NoteTag.joins(:note).merge(Note.published).where(tag_id: tags.map(&:id)).group(:tag_id).count

        render json: {
          items: tags.map do |tag|
            { id: tag.id, name: tag.name, notes_count: counts.fetch(tag.id, 0) }
          end
        }
      end
    end
  end
end
