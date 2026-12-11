# 个人中心接口：任何已登录用户都能操作「自己」，无需额外权限。
module Api
  module V1
    class ProfilesController < BaseController
      # 安全活动时间线默认每页条数（可用 per_page 覆盖，上限 100）
      SECURITY_EVENT_PER_PAGE = 20

      def show
        render json: {
          user: UserSerializer.render(current_user),
          roles: current_user.roles.map { |role| { id: role.id, name: role.name, code: role.code } },
          permissions: current_user.permission_codes,
          otp_setup_required: current_user.strong_auth_required?
        }
      end

      def update
        current_user.update!(profile_params)

        # 换邮箱属于账号敏感变更：通知发到旧邮箱，避免新邮箱被他人控制时提醒落空
        if (email_change = current_user.saved_change_to_email)
          UserMailer.notify_security(
            current_user,
            "登录邮箱已修改",
            "你的账号登录邮箱已由 #{email_change.first} 变更为 #{current_user.email}。如非本人操作，请立即联系管理员。",
            to: email_change.first
          )
          SecurityEvent.record!(
            user: current_user,
            action: "email_change",
            detail: "#{email_change.first} → #{current_user.email}",
            ip: request.remote_ip
          )
        end

        render json: UserSerializer.render(current_user.reload)
      end

      # PATCH /api/v1/profile/password
      def password
        # 改自己的密码必须先验证当前密码
        unless current_user.authenticate(params[:current_password].to_s)
          return render_error(:unprocessable_content, "当前密码不正确", current_password: ["当前密码不正确"])
        end

        if params[:password].to_s != params[:password_confirmation].to_s
          return render_error(:unprocessable_content, "两次输入的新密码不一致",
                              password_confirmation: ["两次输入的新密码不一致"])
        end

        current_user.update!(password: params[:password], password_confirmation: params[:password_confirmation])
        UserMailer.notify_security(
          current_user,
          "登录密码已修改",
          "你的账号登录密码刚刚被修改，所有已登录设备已下线。如非本人操作，请立即通过「忘记密码」重置。"
        )
        SecurityEvent.record!(user: current_user, action: "password_change", ip: request.remote_ip)
        render json: { message: "密码修改成功，请重新登录" }
      end

      # GET /api/v1/profile/security_events
      # 最近安全活动：个人中心时间线，只返回本人的流水，支持翻页
      def security_events
        per = params[:per_page].to_i
        per = SECURITY_EVENT_PER_PAGE if per <= 0
        events = current_user.security_events.recent.page(page).per([per, 100].min)

        render json: {
          items: events.map { |event|
            {
              id: event.id,
              action: event.action,
              label: event.label,
              detail: event.detail,
              detail_code: event.detail_code,
              ip: event.ip,
              created_at: event.created_at.iso8601
            }
          },
          meta: pagination_meta(events)
        }
      end

      private

      # 白名单只有 name 和 email：不允许改密码和启用状态
      def profile_params
        params.permit(:name, :email)
      end
    end
  end
end
