module Api
  module V1
    # 个人中心：我发布的内容、我的收藏、我点赞的内容
    class MeController < BaseController
      # GET /api/v1/me/notes
      # 作者自己的内容：已发布 + 已下架（下架态给作者看到处理结果，前端置灰提示）
      def notes
        render_notes(current_user.notes.where(status: %i[published archived]).sorted)
      end

      # GET /api/v1/me/favorites
      # 只返回仍可访问的内容，避免收藏里残留已下架 / 频道已下线的内容点进去 404
      def favorites
        scope = Note
          .published
          .in_enabled_channels
          .joins(:note_favorites)
          .where(note_favorites: { user_id: current_user.id })
          .order("note_favorites.created_at DESC")
        render_notes(scope, all_favorited: true)
      end

      # GET /api/v1/me/likes
      def likes
        scope = Note
          .published
          .in_enabled_channels
          .joins(:note_likes)
          .where(note_likes: { user_id: current_user.id })
          .order("note_likes.created_at DESC")
        render_notes(scope)
      end

      # GET /api/v1/me/notes/:id/reviews —— 作者看自己某条内容的审核历史
      # 审核人姓名会脱敏（审核员 N），审核意见全量可见
      def note_reviews
        note = current_user.notes.find(params[:id])
        items = note.note_reviews.timeline.map do |r|
          {
            id: r.id,
            action: r.action,
            from_status: Note::STATUSES.key(r.from_status),
            to_status: Note::STATUSES.key(r.to_status),
            reason: r.reason,
            # 作者侧：自己操作或系统触发 → 真实名；审核员操作 → 脱敏
            reviewer_display: (r.reviewer == current_user || r.reviewer.nil?) ? reviewer_label(r) : "审核员 #{r.reviewer.id % 9 + 1}",
            created_at: r.created_at.iso8601
          }
        end
        render json: { items: items }
      end

      private

      def render_notes(scope, all_favorited: false)
        paginated = paginate(scope.includes(:user))
        note_ids = paginated.map(&:id)

        liked_ids = NoteLike.where(user_id: current_user.id, note_id: note_ids).pluck(:note_id).to_set
        favorited_ids = if all_favorited
          note_ids.to_set
        else
          NoteFavorite.where(user_id: current_user.id, note_id: note_ids).pluck(:note_id).to_set
        end

        render json: {
          items: NoteSerializer.render_collection(paginated, liked_ids: liked_ids, favorited_ids: favorited_ids),
          meta: pagination_meta(paginated)
        }
      end
    end
  end
end
