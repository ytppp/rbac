# 登录日志查询：后台安全审计入口，可按邮箱 / IP、结果、异常标记筛选。
module Api
  module V1
    class LoginLogsController < BaseController
      def index
        authorize!("system:login_log:list")

        scope = LoginLog.recent.includes(:user).search(params[:keyword])
        unless params[:success].blank?
          success = ActiveModel::Type::Boolean.new.cast(params[:success])
          scope = scope.where(success: success) unless success.nil?
        end
        scope = scope.abnormal_only if params[:abnormal].to_s == "true"

        paginated = paginate(scope)
        # 一次查出本页涉及的有效会话，避免逐行查询
        active_sids = UserSession.active.where(sid: paginated.map(&:sid).compact).pluck(:sid).to_set

        render json: {
          items: paginated.map { |log| log_json(log, active_sids) },
          summary: {
            total: LoginLog.count,
            abnormal: LoginLog.abnormal_only.count,
            # 待办角标用：只算还没确认处理过的异常登录
            unhandled_abnormal: LoginLog.unhandled_abnormal.count,
            failed: LoginLog.failed.count
          },
          meta: pagination_meta(paginated)
        }
      end

      # PATCH /api/v1/login_logs/:id/handle —— 单条异常登录标记为已处理
      def handle
        authorize!("system:login_log:list")

        log = LoginLog.find(params[:id])
        log.update!(handled_at: Time.current, handled_by_id: current_user.id)

        render json: log_json(log)
      end

      # PATCH /api/v1/login_logs/handle_all —— 把当前所有未处理异常登录一次清掉
      def handle_all
        authorize!("system:login_log:list")

        LoginLog.unhandled_abnormal.update_all(
          handled_at: Time.current,
          handled_by_id: current_user.id,
          updated_at: Time.current
        )

        render json: { unhandled_abnormal: 0 }
      end

      # DELETE /api/v1/login_logs/:id/session —— 下线该次登录对应的设备
      def revoke_session
        authorize!("system:login_log:list")

        log = LoginLog.find(params[:id])
        return render_error(:unprocessable_content, "该记录没有关联的登录会话") if log.sid.blank?

        session = log.user&.user_sessions&.find_by(sid: log.sid)
        return render_error(:unprocessable_content, "该会话已失效或不存在") unless session&.active?

        session.revoke!
        write_audit_log(
          action: "revoke_session",
          target_type: "UserSession",
          target_id: session.id,
          target_label: "#{log.email} · #{log.ip}",
          before: { "revoked_at" => nil },
          after: { "revoked_at" => session.revoked_at.iso8601 }
        )

        # 会话已撤销，返回的 session_active 会变成 false
        render json: log_json(log)
      end

      private

      def log_json(log, active_sids = nil)
        active = if active_sids
                   active_sids.include?(log.sid)
                 else
                   log.sid.present? && log.user&.user_sessions&.active&.exists?(sid: log.sid) || false
                 end

        {
          id: log.id,
          user_id: log.user_id,
          user_name: log.user&.name,
          email: log.email,
          ip: log.ip,
          user_agent: log.user_agent,
          sid: log.sid,
          # 会话仍在有效期内时，后台可以一键下线该设备
          session_active: active,
          success: log.success,
          failure_reason: log.failure_reason,
          abnormal: log.abnormal,
          abnormal_reason: log.abnormal_reason,
          handled: log.handled_at.present?,
          handled_at: log.handled_at&.iso8601,
          created_at: log.created_at.iso8601
        }
      end
    end
  end
end
