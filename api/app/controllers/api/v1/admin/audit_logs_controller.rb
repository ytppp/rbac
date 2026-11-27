# 操作审计日志：只读查询，按操作人 / 动作 / 对象类型 / 时间范围筛选。
module Api
  module V1
    module Admin
      class AuditLogsController < Api::V1::BaseController
        def index
          authorize!("system:audit:list")

          scope = AdminAuditLog.search(params[:keyword]).recent
          scope = scope.where(user_id: params[:user_id]) if params[:user_id].present?
          # 注意：不能叫 action，Rails 的 params[:action] 是控制器动作名
          scope = scope.where(action: params[:action_type]) if params[:action_type].present?
          scope = scope.where(target_type: params[:target_type]) if params[:target_type].present?

          start_at = parsed_time(params[:start_at])
          end_at = parsed_time(params[:end_at])
          scope = scope.where("admin_audit_logs.created_at >= ?", start_at) if start_at
          scope = scope.where("admin_audit_logs.created_at <= ?", end_at) if end_at

          paginated = paginate(scope.includes(:user))

          render json: {
            items: paginated.map { |log| audit_log_json(log) },
            filters: {
              actions: AdminAuditLog::ACTIONS.map do |action|
                { value: action, text: AdminAuditLog::ACTION_TEXT[action] || action }
              end,
              target_types: AdminAuditLog::TARGET_TYPES.map do |type|
                { value: type, text: AdminAuditLog::TARGET_TYPE_TEXT[type] || type }
              end
            },
            meta: pagination_meta(paginated)
          }
        end

        private

        def audit_log_json(log)
          {
            id: log.id,
            action: log.action,
            action_text: log.action_text,
            target_type: log.target_type,
            target_type_text: log.target_type_text,
            target_id: log.target_id,
            target_label: log.target_label,
            changeset: log.changeset,
            ip: log.ip,
            created_at: log.created_at.iso8601,
            # 操作人账号被删除后为 null，前端显示「已删除用户」
            operator: log.user && {
              id: log.user.id,
              name: log.user.name,
              email: log.user.email
            }
          }
        end

        def parsed_time(value)
          return nil if value.blank?

          Time.zone.parse(value.to_s)
        rescue ArgumentError
          nil
        end
      end
    end
  end
end
