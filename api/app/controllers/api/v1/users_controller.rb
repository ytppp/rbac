# 用户管理接口（增删改查）。
module Api
  module V1
    class UsersController < BaseController
      # 单个用户操作的权限码：先校验权限再加载记录，
      # 否则无权限的人可以通过 404 / 403 的差异判断某个 id 是否存在
      MEMBER_PERMISSIONS = {
        "show" => "system:user:list",
        "profile" => "system:user:list",
        "update" => "system:user:update",
        "status" => "system:user:update",
        "ban" => "system:user:update",
        "unban" => "system:user:update",
        "mute" => "system:user:update",
        "unmute" => "system:user:update",
        "reset_password" => "system:user:update",
        "reset_passkeys" => "system:user:update",
        "destroy" => "system:user:delete"
      }.freeze

      before_action :authorize_member!, only: MEMBER_PERMISSIONS.keys
      before_action :set_user, only: MEMBER_PERMISSIONS.keys
      # 超级管理员账号受保护，非超管不得改动其任何信息
      before_action :ensure_target_manageable!,
                    only: %i[update destroy status reset_password reset_passkeys ban unban mute unmute]

      def index
        authorize!("system:user:list")

        scope = User.includes(:roles).search(params[:keyword])
        scope = scope.where(status: params[:status]) if params[:status].present?
        if params[:role_id].present?
          scope = scope.where(id: UserRole.where(role_id: params[:role_id]).select(:user_id))
        end

        paginated = paginate(scope.order(id: :desc))

        render json: {
          items: UserSerializer.render_collection(paginated),
          meta: pagination_meta(paginated)
        }
      end

      def show
        render json: UserSerializer.render(@user)
      end

      # GET /api/v1/users/:id/profile —— 用户详情：发布、评论、被举报、登录记录
      def profile
        notes = @user.notes.order(created_at: :desc)
        comments = @user.comments.includes(:note).order(created_at: :desc)
        reports = received_reports(notes, comments)
        login_logs = LoginLog.where(user_id: @user.id).recent

        render json: {
          user: UserSerializer.render(@user),
          stats: {
            notes_count: notes.count,
            comments_count: comments.count,
            reports_count: reports.count,
            login_count: login_logs.count,
            abnormal_login_count: login_logs.abnormal_only.count
          },
          notes: notes.limit(20).map do |note|
            {
              id: note.id,
              title: note.title,
              cover_url: note.cover_url,
              status: note.status,
              channel: note.channel,
              likes_count: note.likes_count,
              created_at: note.created_at.iso8601
            }
          end,
          comments: comments.limit(20).map do |comment|
            {
              id: comment.id,
              content: comment.content,
              note_id: comment.note_id,
              note_title: comment.note&.title,
              likes_count: comment.likes_count,
              created_at: comment.created_at.iso8601
            }
          end,
          reports: reports.limit(20).map { |report| report_json(report) },
          login_logs: login_logs.limit(10).map { |log| login_log_json(log) }
        }
      end

      def create
        authorize!("system:user:create")

        user = User.new(user_params)

        User.transaction do
          user.save!
          user.role_ids = permitted_role_ids if params.key?(:role_ids)
        end

        write_audit_log(
          action: "create",
          target_type: "User",
          target_id: user.id,
          target_label: user.email,
          after: user_audit_snapshot(user.reload)
        )

        render json: UserSerializer.render(user.reload), status: :created
      end

      def update
        before = user_audit_snapshot(@user)

        User.transaction do
          @user.update!(user_params)
          @user.role_ids = permitted_role_ids if params.key?(:role_ids)
        end

        write_audit_log(
          action: "update",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: user_audit_snapshot(@user.reload)
        )

        render json: UserSerializer.render(@user.reload)
      end

      def destroy
        raise ForbiddenError, "不能删除自己" if @user.id == current_user.id

        before = user_audit_snapshot(@user)
        @user.destroy!
        write_audit_log(
          action: "delete",
          target_type: "User",
          target_id: before["id"],
          target_label: before["email"],
          before: before.except("id")
        )

        render json: { message: "删除成功" }
      end

      # PATCH /api/v1/users/:id/status
      def status
        raise ForbiddenError, "不能禁用自己" if @user.id == current_user.id

        before_status = @user.status
        new_status = params.require(:status)
        updates = { status: new_status }
        # 手动启用即视为解封，清空封禁信息
        if new_status.to_s == "enabled" || new_status.to_i == User.statuses["enabled"]
          updates[:banned_until] = nil
          updates[:ban_reason] = nil
        end
        @user.update!(updates)
        write_audit_log(
          action: "status",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: { "status" => before_status },
          after: { "status" => @user.status }
        )

        render json: UserSerializer.render(@user.reload)
      end

      # PATCH /users/:id/ban —— 封禁：原因 + 时长（永久或 N 天）
      def ban
        raise ForbiddenError, "不能封禁自己" if @user.id == current_user.id

        reason = params[:reason].to_s.strip
        raise ActionController::ParameterMissing, :reason if reason.blank?

        permanent = params[:permanent].to_s == "true" || params[:duration_days].blank?
        days = params[:duration_days].to_i
        raise ForbiddenError, "封禁时长必须大于 0 天" unless permanent || days.positive?

        banned_until = permanent ? nil : Time.current + days.days
        before = user_audit_snapshot(@user)
        @user.update!(status: :disabled, ban_reason: reason, banned_until: banned_until)
        write_audit_log(
          action: "ban",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: user_audit_snapshot(@user.reload)
        )
        # 临时封禁到点自动解禁；永久封禁不排期
        UserBanExpiryJob.set(wait_until: banned_until).perform_later(@user.id) if banned_until

        Notification.create!(
          user_id: @user.id,
          action: "system",
          title: "账号已被封禁",
          body: "你的账号已被封禁#{banned_until ? "至 #{banned_until.strftime('%Y-%m-%d %H:%M')}" : '（永久）'}。原因：#{reason}"
        )

        render json: UserSerializer.render(@user.reload)
      end

      # PATCH /users/:id/unban —— 手动解封
      def unban
        raise ForbiddenError, "不能解封自己" if @user.id == current_user.id

        before = user_audit_snapshot(@user)
        @user.update!(status: :enabled, ban_reason: nil, banned_until: nil)
        write_audit_log(
          action: "unban",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: user_audit_snapshot(@user.reload)
        )
        Notification.create!(
          user_id: @user.id,
          action: "system",
          title: "账号已解封",
          body: "你的账号封禁已被管理员解除，现已恢复正常使用。"
        )

        render json: UserSerializer.render(@user.reload)
      end

      # PATCH /users/:id/mute —— 禁言：只限制评论，不影响登录
      def mute
        raise ForbiddenError, "不能禁言自己" if @user.id == current_user.id

        reason = params[:reason].to_s.strip
        raise ActionController::ParameterMissing, :reason if reason.blank?

        days = params[:duration_days].to_i
        raise ForbiddenError, "禁言时长必须大于 0 天" unless days.positive?

        muted_until = Time.current + days.days
        before = user_audit_snapshot(@user)
        @user.update!(mute_reason: reason, muted_until: muted_until)
        write_audit_log(
          action: "mute",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: user_audit_snapshot(@user.reload)
        )
        Notification.create!(
          user_id: @user.id,
          action: "system",
          title: "账号已被禁言",
          body: "你已被禁言至 #{muted_until.strftime('%Y-%m-%d %H:%M')}，期间无法发表评论。原因：#{reason}"
        )

        render json: UserSerializer.render(@user.reload)
      end

      # PATCH /users/:id/unmute —— 解除禁言
      def unmute
        before = user_audit_snapshot(@user)
        @user.update!(mute_reason: nil, muted_until: nil)
        write_audit_log(
          action: "unmute",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: user_audit_snapshot(@user.reload)
        )
        Notification.create!(
          user_id: @user.id,
          action: "system",
          title: "禁言已解除",
          body: "你的账号禁言已被管理员解除，现在可以正常发表评论。"
        )

        render json: UserSerializer.render(@user.reload)
      end

      # PATCH /api/v1/users/:id/password  管理员重置密码
      def reset_password
        # 改自己的密码走个人中心（会校验当前密码），此接口供管理员帮他人重置
        raise ForbiddenError, "请到个人中心修改自己的密码" if @user.id == current_user.id

        @user.update!(password_params)
        # 审计日志只记录「谁重置了谁的密码」，绝不落密码字段
        write_audit_log(
          action: "reset_password",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email
        )

        render json: { message: "密码已重置" }
      end

      # PATCH /api/v1/users/:id/passkeys/reset
      # 管理员重置他人的两步验证：解绑全部 Passkey，解决设备丢失 / 换手机后登录不进来的兜底
      def reset_passkeys
        raise ForbiddenError, "请到个人中心管理自己的两步验证" if @user.id == current_user.id

        before = { "passkeys" => @user.webauthn_credentials.pluck(:nickname) }
        @user.webauthn_credentials.destroy_all
        write_audit_log(
          action: "reset_passkeys",
          target_type: "User",
          target_id: @user.id,
          target_label: @user.email,
          before: before,
          after: { "passkeys" => [] }
        )

        # 重置等同于关闭两步验证：通知本人并写入安全活动，避免管理员操作无迹可查
        UserMailer.notify_security(
          @user,
          "两步验证已被管理员重置",
          "管理员重置了你账号的两步验证，已解绑全部 Passkey，之后登录后台只需密码。如非本人申请，请立即重新绑定并修改密码。"
        )
        SecurityEvent.record!(
          user: @user, action: "otp_disable", detail_code: "admin_reset", ip: request.remote_ip
        )

        render json: { message: "已重置该用户的两步验证" }
      end

      private

      # 权限前置校验：在 set_user 之前执行，保证无权限时统一 403
      def authorize_member!
        authorize!(MEMBER_PERMISSIONS.fetch(action_name))
      end

      def set_user
        @user = User.find(params[:id])
      end

      # 审计快照：只放业务字段，排除密码等敏感信息
      def user_audit_snapshot(user)
        {
          "id" => user.id,
          "email" => user.email,
          "name" => user.name,
          "status" => user.status,
          "role_ids" => user.role_ids.sort,
          "ban_reason" => user.ban_reason,
          "banned_until" => user.banned_until&.iso8601,
          "mute_reason" => user.mute_reason,
          "muted_until" => user.muted_until&.iso8601
        }
      end

      # 该用户的内容 / 评论收到的举报
      def received_reports(notes, comments)
        Report
          .where(note_id: notes.select(:id))
          .or(Report.where(comment_id: comments.select(:id)))
          .includes(:user, :note, :comment)
          .recent
      end

      def report_json(report)
        target_type = report.comment_id.present? ? "comment" : "note"
        target_title = if target_type == "comment"
          report.comment&.content.to_s.truncate(60)
        else
          report.note&.title
        end

        {
          id: report.id,
          reason: report.reason,
          detail: report.detail,
          status: report.status,
          target_type: target_type,
          target_title: target_title,
          note_title: report.note&.title || report.comment&.note&.title,
          reporter: report.user && { id: report.user.id, name: report.user.name },
          created_at: report.created_at.iso8601
        }
      end

      def login_log_json(log)
        {
          id: log.id,
          ip: log.ip,
          user_agent: log.user_agent,
          success: log.success,
          failure_reason: log.failure_reason,
          abnormal: log.abnormal,
          abnormal_reason: log.abnormal_reason,
          created_at: log.created_at.iso8601
        }
      end

      def ensure_target_manageable!
        return if current_user.super_admin?
        return unless @user.super_admin?

        raise ForbiddenError, "超级管理员账号仅超级管理员可操作"
      end

      def user_params
        permitted = params.permit(:email, :name, :status)
        # 密码传了才带上，避免只改昵称时把密码覆盖为空
        permitted[:password] = params[:password] if params[:password].present?
        permitted[:password_confirmation] = params[:password_confirmation] if params[:password_confirmation].present?
        permitted
      end

      def password_params
        params.permit(:password, :password_confirmation)
      end

      # 只有超级管理员可以分配「超级管理员」角色
      def permitted_role_ids
        ids = Array(params[:role_ids]).map(&:to_i).uniq
        return ids if current_user.super_admin?
        return ids unless Role.where(id: ids, code: Role::SUPER_ADMIN_CODE).exists?

        raise ForbiddenError, "只有超级管理员可以分配「超级管理员」角色"
      end
    end
  end
end
