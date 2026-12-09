# 所有 V1 接口控制器的父类，集中存放认证、授权、分页与统一错误响应等公共逻辑。
module Api
  module V1
    class BaseController < ActionController::API
      include RateLimitable

      # 未完成强认证的高权限账号，只放行「完成绑定」所必需的接口；
      # 登录设备与安全活动也必须放行，否则账号被盗时无法先止损再绑定
      OTP_SETUP_ALLOWED_ACTIONS = {
        "api/v1/auth" => %w[me logout],
        "api/v1/profiles" => %w[show update password security_events],
        "api/v1/otp" => %w[setup confirm destroy recovery_codes],
        # 绑定 Passkey 同样能通过强制策略，相关接口必须放行
        "api/v1/webauthn" => %w[index registration_options create destroy],
        "api/v1/sessions" => %w[index destroy destroy_others],
        "api/v1/menus" => %w[index]
      }.freeze

      before_action :authenticate_user!

      rescue_from AuthError, with: :render_unauthorized
      rescue_from ForbiddenError, with: :render_forbidden
      rescue_from RateLimitedError, with: :render_too_many_requests
      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
      rescue_from ActiveRecord::RecordInvalid, with: :render_record_invalid
      rescue_from ActiveRecord::RecordNotUnique, with: :render_record_not_unique
      rescue_from ActiveRecord::RecordNotDestroyed, with: :render_record_not_destroyed
      rescue_from ActionController::ParameterMissing, with: :render_parameter_missing

      private

      attr_reader :current_user, :current_session

      # ---------- 认证 ----------

      def authenticate_user!
        raise AuthError, "未登录,请先登录" if bearer_token.blank?

        payload = JsonWebToken.decode(bearer_token)
        @current_user = User.find_by(id: payload[:user_id])

        raise AuthError, "账号不存在，请重新登录" if @current_user.nil?
        # token 版本号不一致 = 改密 / 封禁等操作已吊销旧凭证
        raise AuthError, "登录状态已失效，请重新登录" unless token_version_match?(@current_user, payload)
        # 会话不存在或已被下线（主动退出 / 其他设备下线）都视为登录失效
        @current_session = active_session_for(@current_user, payload)
        raise AuthError, "登录状态已失效，请重新登录" if @current_session.nil?

        # 已禁用的账号即使 token 未过期也不允许访问；临时封禁到期则自动解禁
        if @current_user.disabled?
          @current_user.lift_expired_ban!
          raise AuthError, "账号已被禁用，请联系管理员" if @current_user.disabled?
        end

        @current_session.touch_seen!

        # 高权限账号必须先完成强认证（两步验证或 Passkey），否则只能停在绑定流程里
        enforce_otp_setup!
      end

      # 强制策略：后端兜底，避免只靠前端跳转被绕过
      def enforce_otp_setup!
        return unless @current_user.otp_setup_required?
        return if OTP_SETUP_ALLOWED_ACTIONS.fetch(controller_path, []).include?(action_name)

        raise ForbiddenError, "你的账号权限较高，请先在个人中心开启两步验证或绑定 Passkey"
      end

      def bearer_token
        header = request.headers["Authorization"].to_s
        return nil unless header.start_with?("Bearer ")

        header.split(" ", 2).last.presence
      end

      # 可选认证：带了有效 token 就识别用户，没带或无效也不报错
      def optional_authenticate_user!
        return if bearer_token.blank?

        payload = JsonWebToken.decode(bearer_token)
        @current_user = User.find_by(id: payload[:user_id])
        @current_user = nil if @current_user && !token_version_match?(@current_user, payload)
        if @current_user&.disabled?
          @current_user.lift_expired_ban!
          @current_user = nil if @current_user.disabled?
        end
        if @current_user
          @current_session = active_session_for(@current_user, payload)
          @current_user = nil if @current_session.nil?
        end
      rescue AuthError
        @current_user = nil
        @current_session = nil
      end

      # 旧 token 没有 ver 字段时按 0 处理，未升过版本的老用户仍然有效
      def token_version_match?(user, payload)
        JsonWebToken.token_version_of(payload) == user.token_version.to_i
      end

      # token 必须对应一条未下线的会话；没有 sid 的旧 token 直接拒绝
      def active_session_for(user, payload)
        sid = payload[:sid].to_s
        return nil if sid.blank?

        UserSession.active.find_by(sid: sid, user_id: user.id)
      end

      # 登录成功时创建会话：设备信息落库，sid 同时写进 access / refresh token
      def start_session(user)
        UserSession.create!(
          user: user,
          sid: SecureRandom.uuid,
          ip: request.remote_ip,
          user_agent: request.user_agent,
          last_seen_at: Time.current
        )
      end

      # 登录成功后的统一会话响应：密码、两步验证、Passkey 三条链路共用。
      # 每次都签发新的 refresh 票据并把指纹写回会话，旧票据随即失效（轮换）。
      def session_payload(user, session)
        refresh_jti = SecureRandom.uuid
        refresh_token = JsonWebToken.encode_refresh(
          user.id, token_version: user.token_version, sid: session.sid, jti: refresh_jti
        )
        session.rotate_refresh_token!(refresh_jti)

        {
          access_token: JsonWebToken.encode_access(user.id, token_version: user.token_version, sid: session.sid),
          refresh_token: refresh_token,
          token_type: "Bearer",
          expires_in: JsonWebToken.access_expire_in.to_i,
          user: UserSerializer.render(user),
          roles: user.role_codes,
          permissions: user.permission_codes,
          # 高权限账号未完成强认证时为 true，前端据此强制进入绑定流程
          otp_setup_required: user.otp_setup_required?
        }
      end

      # ---------- 授权 ----------

      def authorize!(*codes)
        return true if current_user.super_admin?
        return true if codes.all? { |code| granted_codes.include?(code) }

        raise ForbiddenError, "无权限执行该操作（需要权限：#{codes.join(' 或 ')}）"
      end

      def authorize_any!(*codes)
        return true if current_user.super_admin?
        return true if codes.any? { |code| granted_codes.include?(code) }

        raise ForbiddenError, "无权限执行该操作（需要权限：#{codes.join(' 或 ')}）"
      end

      # 当前用户拥有的权限码集合（同一请求内记忆化，只查一次库）
      def granted_codes
        @granted_codes ||= current_user.permission_codes
      end

      # ---------- 分页 ----------

      # 页码至少为 1
      def page
        [params[:page].to_i, 1].max
      end

      # 每页条数默认 10，上限 100，防止一次拉走整张表
      def per_page
        value = params[:per_page].to_i
        return 10 if value <= 0

        [value, 100].min
      end

      def paginate(scope)
        scope.page(page).per(per_page)
      end

      def pagination_meta(paginated)
        {
          page: paginated.current_page,
          per_page: paginated.limit_value,
          total: paginated.total_count,
          total_pages: paginated.total_pages
        }
      end

      # ---------- 统一错误响应 ----------

      # 所有错误统一为 { error:, details: } 结构，details 仅在需要时附加
      def render_error(status, message, details = nil)
        body = { error: message }
        body[:details] = details if details.present?
        render json: body, status: status
      end

      def render_unauthorized(exception)
        render_error(:unauthorized, exception.message)
      end

      def render_forbidden(exception)
        render_error(:forbidden, exception.message)
      end

      def render_too_many_requests(exception)
        render_error(:too_many_requests, exception.message)
      end

      def render_not_found(exception)
        render_error(:not_found, "记录不存在或已被删除", exception.message)
      end

      def render_record_invalid(exception)
        render_error(:unprocessable_content, "数据校验失败", exception.record.errors.to_hash)
      end

      # 并发下的唯一索引冲突：给前端一个可读的提示，而不是 500
      def render_record_not_unique(_exception)
        render_error(:unprocessable_content, "请勿重复提交")
      end

      def render_record_not_destroyed(exception)
        render_error(:unprocessable_content, exception.record.errors.full_messages.join("；"))
      end

      def render_parameter_missing(exception)
        render_error(:bad_request, "缺少必要参数：#{exception.param}")
      end

      # 审核流水 reviewer 的"真实名"兜底：nil 表示系统自动触发
      def reviewer_label(review)
        return "系统" if review.reviewer.nil?

        review.reviewer.name
      end

      # ---------- 审计日志 ----------

      # 记录后台写操作。before / after 传业务字段 Hash，落库为 { before:, after: }；
      # 涉及密码的操作不要传密码字段，避免敏感信息落库。
      def write_audit_log(action:, target_type:, target_id:, target_label:, before: nil, after: nil)
        AdminAuditLog.create!(
          user: current_user,
          action: action.to_s,
          target_type: target_type.to_s,
          target_id: target_id,
          target_label: target_label.to_s,
          changeset: { "before" => before, "after" => after }.compact,
          ip: request.remote_ip
        )
      end
    end
  end
end
