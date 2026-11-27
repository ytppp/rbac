module Api
  module V1
    module Admin
      # 举报处理：查看举报，选择明确处置动作，处理结果回流给举报人与内容作者。
      # 处置动作：下架内容 / 删除评论 / 警告作者 / 封禁用户 / 驳回举报。
      class ReportsController < Api::V1::BaseController
        DISPOSITIONS = %w[archive_note delete_comment warn_author ban_user reject].freeze

        def index
          authorize!("content:report:list")

          scope = Report.includes(:user, :handler, :note, comment: %i[user note]).recent
          scope = scope.where(status: params[:status]) if params[:status].present?
          paginated = paginate(scope)

          render json: {
            items: paginated.map { |report| report_json(report) },
            meta: pagination_meta(paginated)
          }
        end

        def update
          authorize!("content:report:handle")

          report = Report.find(params[:id])
          disposition = params[:disposition].to_s.presence || "reject"
          raise ForbiddenError, "不支持的处置方式：#{disposition}" unless DISPOSITIONS.include?(disposition)

          previous_status = report.status

          report.transaction do
            apply_disposition!(report, disposition)
            report.update!(
              status: disposition == "reject" ? :ignored : :resolved,
              handled_by: current_user.id,
              handled_at: Time.current
            )
          end

          write_audit_log(
            action: "handle_report",
            target_type: "Report",
            target_id: report.id,
            target_label: "举报 ##{report.id}",
            before: { "status" => previous_status, "disposition" => nil },
            after: { "status" => report.status, "disposition" => disposition, "remark" => params[:remark].presence }
          )

          # 无论处置结果如何，都告知举报人「已处理」
          NotificationJob.perform_later(user_id: report.user_id, action: "report", note_id: report.note_id)

          render json: report_json(report.reload)
        end

        private

        # 按处置动作修改业务数据
        def apply_disposition!(report, disposition)
          case disposition
          when "archive_note"
            note = report.note
            raise ActiveRecord::RecordNotFound, "举报关联的内容不存在" if note.nil?

            note.update!(status: :archived)
            NotificationJob.perform_later(user_id: note.user_id, action: "review", note_id: note.id) if note.user_id.present?
          when "delete_comment"
            comment = report.comment
            raise ActiveRecord::RecordNotFound, "举报关联的评论不存在" if comment.nil?

            # 评论删除会级联删除其举报记录；先把本条举报脱钩并落到内容上，保留处理历史
            report.update_columns(note_id: report.note_id || comment.note_id, comment_id: nil)
            comment.destroy!
          when "warn_author"
            author = offending_user(report)
            raise ActiveRecord::RecordNotFound, "被举报内容的作者不存在" if author.nil?

            NotificationJob.perform_later(user_id: author.id, action: "warn", note_id: report.note_id)
          when "ban_user"
            author = offending_user(report)
            raise ActiveRecord::RecordNotFound, "被举报内容的作者不存在" if author.nil?
            raise ForbiddenError, "超级管理员账号不可封禁" if author.super_admin?

            author.update!(status: :disabled)
          when "reject"
            # 驳回举报：不改动业务数据，仅记录处理结论
          end
        end

        # 被举报内容的作者：评论举报取评论作者，内容举报取内容作者
        def offending_user(report)
          report.comment ? report.comment.user : report.note&.user
        end

        def report_json(report)
          {
            id: report.id,
            reason: report.reason,
            detail: report.detail,
            status: report.status,
            created_at: report.created_at.iso8601,
            handled_at: report.handled_at&.iso8601,
            reporter: { id: report.user_id, name: report.user.name },
            handler: report.handler && { id: report.handler.id, name: report.handler.name },
            # 举报内容时的目标：返回全文，便于管理员在详情里直接判断
            note: report.note && {
              id: report.note.id,
              title: report.note.title,
              status: report.note.status,
              channel: report.note.channel,
              author_name: report.note.author_name,
              cover_url: report.note.cover_url,
              content: report.note.content,
              sections: report.note.sections,
              user_id: report.note.user_id,
              created_at: report.note.created_at.iso8601
            },
            # 举报评论时的目标；举报内容时为空
            comment: report.comment && {
              id: report.comment.id,
              content: report.comment.content,
              author: report.comment.user && { id: report.comment.user.id, name: report.comment.user.name },
              note_id: report.comment.note_id,
              note_title: report.comment.note&.title
            }
          }
        end
      end
    end
  end
end
