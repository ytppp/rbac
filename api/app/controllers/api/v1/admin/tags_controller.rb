module Api
  module V1
    module Admin
      # 标签维护：用户发布内容时可以创建标签，管理员在这里统一改名 / 排序 / 删除
      class TagsController < Api::V1::BaseController
        # 先校验权限再加载标签，避免无权限时通过 404 / 403 差异探测 id
        ACTION_PERMISSIONS = {
          "update" => "content:tag:update",
          "destroy" => "content:tag:delete"
        }.freeze

        before_action :authorize_action!, only: ACTION_PERMISSIONS.keys
        before_action :set_tag, only: ACTION_PERMISSIONS.keys

        def index
          authorize!("content:tag:list")

          scope = Tag.sorted
          if params[:keyword].present?
            pattern = "%#{Tag.sanitize_sql_like(params[:keyword].to_s.strip)}%"
            scope = scope.where("tags.name ILIKE ?", pattern)
          end

          paginated = paginate(scope)
          render json: {
            items: paginated.map { |tag| tag_json(tag) },
            meta: pagination_meta(paginated)
          }
        end

        def create
          authorize!("content:tag:create")

          tag = Tag.create!(name: params[:name], sort: params[:sort].to_i)
          write_audit_log(
            action: "create",
            target_type: "Tag",
            target_id: tag.id,
            target_label: tag.name,
            after: tag_audit_snapshot(tag)
          )
          render json: tag_json(tag), status: :created
        end

        def update
          before = tag_audit_snapshot(@tag)
          @tag.update!(
            name: params[:name].presence || @tag.name,
            sort: params[:sort].nil? ? @tag.sort : params[:sort].to_i
          )
          write_audit_log(
            action: "update",
            target_type: "Tag",
            target_id: @tag.id,
            target_label: @tag.name,
            before: before,
            after: tag_audit_snapshot(@tag)
          )
          render json: tag_json(@tag)
        end

        def destroy
          before = tag_audit_snapshot(@tag)
          @tag.destroy!
          write_audit_log(
            action: "delete",
            target_type: "Tag",
            target_id: @tag.id,
            target_label: before["name"],
            before: before
          )
          render json: { message: "删除成功" }
        end

        private

        # 权限前置校验：在 set_tag 之前执行，保证无权限时统一 403
        def authorize_action!
          authorize!(ACTION_PERMISSIONS.fetch(action_name))
        end

        def set_tag
          @tag = Tag.find(params[:id])
        end

        def tag_audit_snapshot(tag)
          { "name" => tag.name, "sort" => tag.sort }
        end

        def tag_json(tag)
          {
            id: tag.id,
            name: tag.name,
            notes_count: tag.notes_count,
            sort: tag.sort,
            created_at: tag.created_at.iso8601
          }
        end
      end
    end
  end
end
