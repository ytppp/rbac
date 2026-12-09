# 登录设备管理：查看在线设备、单设备下线、下线其他所有设备。
module Api
  module V1
    class SessionsController < BaseController
      # GET /api/v1/profile/sessions
      def index
        sessions = current_user.user_sessions.active.recent

        render json: {
          items: sessions.map { |session| session_json(session) },
          current_id: current_session.id
        }
      end

      # DELETE /api/v1/profile/sessions/:id
      def destroy
        session = current_user.user_sessions.find(params[:id])

        if session.id == current_session.id
          return render_error(:unprocessable_content, "当前设备请使用退出登录")
        end

        session.revoke!
        render json: { message: "已下线该设备" }
      end

      # DELETE /api/v1/profile/sessions
      # 下线除当前设备以外的全部会话
      def destroy_others
        count = current_user.user_sessions.active.where.not(id: current_session.id)
                          .update_all(revoked_at: Time.current)

        render json: { message: "已下线其他 #{count} 个设备", count: count }
      end

      private

      def session_json(session)
        {
          id: session.id,
          ip: session.ip,
          user_agent: session.user_agent,
          last_seen_at: session.last_seen_at&.iso8601,
          created_at: session.created_at.iso8601,
          current: session.id == current_session.id
        }
      end
    end
  end
end
