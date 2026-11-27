require "csv"

module Api
  module V1
    module Admin
      # 运营数据导出：用户 / 内容 / 举报列表按当前筛选条件导出 CSV。
      # 统一加 UTF-8 BOM，避免 Excel 打开中文乱码。
      class ExportsController < Api::V1::BaseController
        # 单次导出上限，避免一次拉爆内存
        MAX_ROWS = 10_000

        def users
          authorize!("system:user:list")

          scope = User.includes(:roles).search(params[:keyword])
          scope = scope.where(status: params[:status]) if params[:status].present?
          if params[:role_id].present?
            scope = scope.where(id: UserRole.where(role_id: params[:role_id]).select(:user_id))
          end

          rows = scope.order(id: :desc).limit(MAX_ROWS)
          send_csv("users") do |csv|
            csv << %w[ID 邮箱 昵称 状态 角色 最近登录 创建时间]
            rows.each do |user|
              csv << [
                user.id, user.email, user.name, user.status,
                user.roles.map(&:name).join("/"),
                format_time(user.last_login_at), format_time(user.created_at)
              ]
            end
          end
        end

        def notes
          authorize!("content:note:list")

          scope = Note.search(params[:keyword]).in_channel(params[:channel])
          scope = scope.where(status: params[:status]) if params[:status].present?
          # 与内容列表保持一致：没有审核视角只能导出自己的内容
          scope = scope.where(user_id: current_user.id) unless review_privilege?

          rows = scope.sorted.includes(:tags).limit(MAX_ROWS)
          send_csv("notes") do |csv|
            csv << %w[ID 标题 频道 状态 作者 标签 点赞数 创建时间]
            rows.each do |note|
              csv << [
                note.id, note.title, note.channel, note.status, note.author_name,
                note.tags.map(&:name).join("/"), note.likes_count, format_time(note.created_at)
              ]
            end
          end
        end

        def reports
          authorize!("content:report:list")

          scope = Report.includes(:user, :note, comment: :note).recent
          scope = scope.where(status: params[:status]) if params[:status].present?

          rows = scope.limit(MAX_ROWS)
          send_csv("reports") do |csv|
            csv << %w[ID 举报对象 原因 补充说明 举报人 状态 举报时间 处理时间]
            rows.each do |report|
              target = if report.comment
                         "评论：#{report.comment.content}"
                       else
                         "内容：#{report.note&.title}"
                       end
              csv << [
                report.id, target, report.reason, report.detail,
                report.user&.name, report.status,
                format_time(report.created_at), format_time(report.handled_at)
              ]
            end
          end
        end

        private

        def review_privilege?
          current_user.super_admin? || granted_codes.include?("content:review:list")
        end

        def format_time(time)
          time&.strftime("%Y-%m-%d %H:%M:%S")
        end

        def send_csv(prefix)
          data = CSV.generate do |csv|
            yield csv
          end

          send_data "\uFEFF#{data}",
                    filename: "#{prefix}-#{Time.current.strftime('%Y%m%d%H%M')}.csv",
                    type: "text/csv; charset=utf-8"
        end
      end
    end
  end
end
