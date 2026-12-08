# 角色管理接口。
module Api
  module V1
    class RolesController < BaseController
      # 单个角色操作的权限码：先校验权限再加载角色，避免无权限时用 404 / 403 差异探测 id
      ACTION_PERMISSIONS = {
        "show" => "system:role:list",
        "update" => "system:role:update",
        "destroy" => "system:role:delete"
      }.freeze

      before_action :authorize_action!, only: ACTION_PERMISSIONS.keys
      before_action :set_role, only: ACTION_PERMISSIONS.keys

      def index
        authorize!("system:role:list")

        scope = Role.search(params[:keyword])
        scope = scope.where(status: params[:status]) if params[:status].present?

        paginated = paginate(scope.order(id: :asc))

        counts = UserRole.where(role_id: paginated.map(&:id)).group(:role_id).count

        render json: {
          items: paginated.map { |role|
            RoleSerializer.render(role, include_permissions: false, user_count: counts[role.id] || 0)
          },
          meta: pagination_meta(paginated)
        }
      end

      # GET /api/v1/roles/options  下拉选项（用户管理分配角色时使用）
      def options
        authorize_any!("system:role:list", "system:user:list")

        roles = Role.where(status: Role.statuses[:enabled]).order(:id)
        # 非超管不能看到「超级管理员」选项，避免越权提权
        roles = roles.where.not(code: Role::SUPER_ADMIN_CODE) unless current_user.super_admin?

        render json: { items: roles.map { |role| RoleSerializer.render_option(role) } }
      end

      def show
        render json: RoleSerializer.render(@role, user_count: @role.users.count)
      end

      def create
        authorize!("system:role:create")

        role = Role.new(role_params)

        Role.transaction do
          role.save!
          role.permission_ids = permitted_permission_ids if params.key?(:permission_ids)
        end

        write_audit_log(
          action: "create",
          target_type: "Role",
          target_id: role.id,
          target_label: role.name,
          after: role_audit_snapshot(role.reload)
        )

        render json: RoleSerializer.render(role.reload, user_count: 0), status: :created
      end

      def update
        # 内置角色不允许修改 code
        raise ForbiddenError, "内置角色不允许修改编码" if @role.code_locked? && role_params[:code].present? &&
                                                        role_params[:code] != @role.code

        before = role_audit_snapshot(@role)

        Role.transaction do
          @role.update!(role_params)
          @role.permission_ids = permitted_permission_ids if params.key?(:permission_ids)
        end

        write_audit_log(
          action: "update",
          target_type: "Role",
          target_id: @role.id,
          target_label: @role.name,
          before: before,
          after: role_audit_snapshot(@role.reload)
        )

        render json: RoleSerializer.render(@role.reload, user_count: @role.users.count)
      end

      def destroy
        raise ForbiddenError, "内置角色不允许删除" if @role.code_locked?
        raise ForbiddenError, "该角色下仍有用户，请先解除关联" if @role.user_roles.exists?

        before = role_audit_snapshot(@role)
        @role.destroy!
        write_audit_log(
          action: "delete",
          target_type: "Role",
          target_id: @role.id,
          target_label: before["name"],
          before: before
        )

        render json: { message: "删除成功" }
      end

      private

      # 权限前置校验：在 set_role 之前执行，保证无权限时统一 403
      def authorize_action!
        authorize!(ACTION_PERMISSIONS.fetch(action_name))
      end

      def set_role
        @role = Role.find(params[:id])
      end

      # 白名单不含 :built_in，内置标记不允许通过接口修改
      def role_params
        params.permit(:name, :code, :description, :status)
      end

      def permitted_permission_ids
        Array(params[:permission_ids]).map(&:to_i).uniq
      end

      # 审计快照：角色字段 + 关联权限 id
      def role_audit_snapshot(role)
        {
          "name" => role.name,
          "code" => role.code,
          "description" => role.description,
          "status" => role.status,
          "permission_ids" => role.permission_ids.sort
        }
      end
    end
  end
end
