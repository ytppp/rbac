# 权限（菜单 / 按钮）管理的接口。
module Api
  module V1
    class PermissionsController < BaseController
      # 单个权限节点操作的权限码：先校验权限再加载节点，避免无权限时用 404 / 403 差异探测 id
      ACTION_PERMISSIONS = {
        "show" => "system:permission:list",
        "update" => "system:permission:update",
        "destroy" => "system:permission:delete"
      }.freeze

      before_action :authorize_action!, only: ACTION_PERMISSIONS.keys
      before_action :set_permission, only: ACTION_PERMISSIONS.keys

      # 默认返回树形结构；flat=true 或带关键字搜索时返回扁平列表
      def index
        authorize!("system:permission:list")

        scope = Permission.search(params[:keyword])
        scope = scope.where(type: params[:type]) if params[:type].present?
        scope = scope.where(status: params[:status]) if params[:status].present?

        records = scope.sorted

        # 搜索命中往往是零散子节点，拼树会丢父节点，故搜索时返回扁平列表
        flat = params[:flat].to_s == "true" || params[:keyword].present?
        items = flat ? PermissionSerializer.render_collection(records) : Permission.tree(records)

        render json: { items: items }
      end

      # GET /api/v1/permissions/options  上级菜单下拉数据
      def options
        authorize_any!("system:permission:list", "system:role:list")

        # 只有「菜单」能当上级，按钮不能有下级
        menus = Permission.menus.sorted
        render json: { items: menus.map { |permission| PermissionSerializer.render_option(permission) } }
      end

      def show
        render json: PermissionSerializer.render(@permission)
      end

      def create
        authorize!("system:permission:create")

        permission = Permission.new(permission_params)
        permission.save!

        write_audit_log(
          action: "create",
          target_type: "Permission",
          target_id: permission.id,
          target_label: permission.name,
          after: permission_audit_snapshot(permission)
        )

        render json: PermissionSerializer.render(permission), status: :created
      end

      def update
        before = permission_audit_snapshot(@permission)
        @permission.update!(permission_params)
        write_audit_log(
          action: "update",
          target_type: "Permission",
          target_id: @permission.id,
          target_label: @permission.name,
          before: before,
          after: permission_audit_snapshot(@permission.reload)
        )

        render json: PermissionSerializer.render(@permission)
      end

      def destroy
        raise ForbiddenError, "请先删除该节点下的子节点" if @permission.children.exists?
        raise ForbiddenError, "该权限已分配给角色，请先在角色中解除关联" if @permission.role_permissions.exists?

        before = permission_audit_snapshot(@permission)
        @permission.destroy!
        write_audit_log(
          action: "delete",
          target_type: "Permission",
          target_id: @permission.id,
          target_label: before["name"],
          before: before
        )

        render json: { message: "删除成功" }
      end

      private

      # 权限前置校验：在 set_permission 之前执行，保证无权限时统一 403
      def authorize_action!
        authorize!(ACTION_PERMISSIONS.fetch(action_name))
      end

      def set_permission
        @permission = Permission.find(params[:id])
      end

      def permission_params
        params.permit(:name, :code, :type, :parent_id, :path, :component, :icon, :sort, :status)
      end

      # 审计快照：权限节点的全部业务字段
      def permission_audit_snapshot(permission)
        {
          "name" => permission.name,
          "code" => permission.code,
          "type" => permission.type,
          "parent_id" => permission.parent_id,
          "path" => permission.path,
          "component" => permission.component,
          "icon" => permission.icon,
          "sort" => permission.sort,
          "status" => permission.status
        }
      end
    end
  end
end
