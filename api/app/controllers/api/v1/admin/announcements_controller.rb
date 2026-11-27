module Api
  module V1
    module Admin
      # 公告 / 站内信：全员公告或指定用户发送
      class AnnouncementsController < Api::V1::BaseController
        def index
          authorize!("system:message:list")

          paginated = paginate(Announcement.includes(:sender, :user).order(created_at: :desc))

          render json: {
            items: paginated.map { |item| announcement_json(item) },
            meta: pagination_meta(paginated)
          }
        end

        def create
          authorize!("system:message:send")

          target = params[:target].presence || "all"
          raise ForbiddenError, "不支持的发送范围：#{target}" unless Announcement::TARGETS.key?(target.to_sym)

          announcement = Announcement.new(
            title: params[:title].to_s.strip,
            body: params[:body].to_s.strip,
            target: target,
            user_id: target == "user" ? params[:user_id] : nil,
            sender: current_user
          )

          if announcement.target_user?
            user = User.enabled.find_by(id: announcement.user_id)
            raise ActionController::ParameterMissing, :user_id if user.nil?
          end

          Announcement.transaction do
            announcement.save!
            AnnouncementDelivery.call(announcement)
            write_audit_log(
              action: "create",
              target_type: "Announcement",
              target_id: announcement.id,
              target_label: announcement.title,
              after: {
                "title" => announcement.title,
                "target" => announcement.target,
                "user_id" => announcement.user_id,
                "recipients_count" => announcement.recipients_count
              }
            )
          end

          render json: announcement_json(announcement.reload), status: :created
        end

        # GET /admin/announcements/users?keyword=xxx —— 指定用户时搜索账号
        def users
          authorize!("system:message:send")

          keyword = params[:keyword].to_s.strip
          scope = User.enabled.order(:id)
          if keyword.present?
            pattern = "%#{ActiveRecord::Base.sanitize_sql_like(keyword)}%"
            scope = scope.where("name ILIKE :q OR email ILIKE :q", q: pattern)
          end

          render json: {
            items: scope.limit(20).map do |user|
              { id: user.id, name: user.name, email: user.email, avatar_url: user.avatar_url }
            end
          }
        end

        private

        def announcement_json(item)
          {
            id: item.id,
            title: item.title,
            body: item.body,
            target: item.target,
            recipients_count: item.recipients_count,
            created_at: item.created_at.iso8601,
            sender: { id: item.sender_id, name: item.sender&.name },
            user: item.user && { id: item.user.id, name: item.user.name, email: item.user.email }
          }
        end
      end
    end
  end
end
