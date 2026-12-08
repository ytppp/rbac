# 审核模块：独立于内容管理，只有审核视角的用户能访问。
# 这里是审核员的工作台：看待审队列、通过、驳回、批量处理与工作量统计。
module Api
  module V1
    module Admin
      class ReviewsController < Api::V1::BaseController
        # 待审超时阈值（小时）：超过即在前端高亮提醒
        SLA_HOURS = ENV.fetch("REVIEW_SLA_HOURS", 24).to_i

        # 单个内容操作的权限码：先校验权限再加载记录，避免用 404 / 403 差异探测 id
        ACTION_PERMISSIONS = {
          "show" => "content:review:list",
          "approve" => "content:review:approve",
          "reject" => "content:review:reject"
        }.freeze

        before_action :authorize_action!, only: ACTION_PERMISSIONS.keys
        before_action :set_note, only: ACTION_PERMISSIONS.keys

        def index
          authorize!("content:review:list")

          scope = Note.includes(:note_reviews, :tags)
          # 默认只看待审（含 auto_pending 打回来的），显式传 scope=all 看全部
          case params[:scope]
          when "all"
            # 不筛选，保留传进来的 status 过滤
          when "my"
            # 我处理过的：曾经有过 reviewer = current_user 的流水
            my_review_note_ids = NoteReview.where(reviewer: current_user).distinct.pluck(:note_id)
            scope = scope.where(id: my_review_note_ids)
          else
            scope = scope.where(status: "pending")
          end

          scope = scope.where(status: params[:status]) if params[:status].present?
          scope = scope.search(params[:keyword]) if params[:keyword].present?
          scope = scope.in_channel(params[:channel]) if params[:channel].present?
          # 只看超时：待审且最近一次状态流转距今超过 SLA_HOURS
          scope = scope.where(status: "pending").where(id: overdue_note_ids) if params[:overdue].to_s == "true"

          paginated = paginate(scope.sorted)

          # 每条 note 带上最新一条流水的摘要，审核员一眼就能看到上一次状态变更
          items = paginated.map do |note|
            latest = note.note_reviews.timeline.last
            waiting_hours = latest ? ((Time.current - latest.created_at) / 1.hour).round(1) : nil
            {
              id: note.id,
              title: note.title,
              cover_url: note.cover_url,
              author_name: note.author_name,
              user_id: note.user_id,
              channel: note.channel,
              status: note.status,
              scheduled_at: note.scheduled_at&.iso8601,
              created_at: note.created_at.iso8601,
              pending_since: latest&.created_at&.iso8601,
              waiting_hours: waiting_hours,
              overdue: note.pending? && latest.present? && latest.created_at <= SLA_HOURS.hours.ago,
              last_action: latest&.action,
              last_reason: latest&.reason
            }
          end

          render json: {
            items: items,
            channels: Note.channel_list_all,
            summary: {
              pending: Note.pending.count,
              overdue: Note.pending.where(id: overdue_note_ids).count
            },
            sla_hours: SLA_HOURS,
            meta: pagination_meta(paginated)
          }
        end

        # GET /admin/reviews/:id —— 审核详情：返回正文、分段图片等完整内容
        def show
          render json: NoteSerializer.render_admin(@note)
        end

        # POST /admin/reviews/:id/approve —— 审核通过
        # 可选 scheduled_at：传未来时间则进入「已排期」，到点由 NotePublishJob 自动发布。
        def approve
          raise ForbiddenError, "只有待审状态才能通过" unless @note.pending?

          scheduled_time = parse_scheduled_at(params[:scheduled_at])
          return if performed?

          previous = @note.status
          if scheduled_time
            @note.update!(status: "scheduled", scheduled_at: scheduled_time)
            write_review(
              @note, previous, "scheduled",
              action: "approve",
              reason: "审核通过，定时于 #{scheduled_time.strftime('%Y-%m-%d %H:%M')} 发布"
            )
            write_audit_log(
              action: "approve",
              target_type: "Note",
              target_id: @note.id,
              target_label: @note.title,
              before: { "status" => previous },
              after: { "status" => @note.status, "scheduled_at" => scheduled_time.iso8601 }
            )
            NotePublishJob.set(wait_until: scheduled_time).perform_later(@note.id)
          else
            @note.update!(status: "published", scheduled_at: nil)
            write_review(@note, previous, "published", action: "approve")
            write_audit_log(
              action: "approve",
              target_type: "Note",
              target_id: @note.id,
              target_label: @note.title,
              before: { "status" => previous },
              after: { "status" => @note.status }
            )
          end

          NotificationJob.perform_later(user_id: @note.user_id, action: "review", note_id: @note.id)
          render json: NoteSerializer.render_admin(@note.reload)
        end

        # POST /admin/reviews/:id/reject —— 审核驳回，必须带 reason
        def reject
          raise ForbiddenError, "只有待审状态才能驳回" unless @note.pending?
          reason = params[:reason].to_s.strip
          raise ActionController::ParameterMissing, :reason if reason.blank?

          previous = @note.status
          @note.update!(status: "rejected")
          write_review(@note, previous, "rejected", action: "reject", reason: reason)
          write_audit_log(
            action: "reject",
            target_type: "Note",
            target_id: @note.id,
            target_label: @note.title,
            before: { "status" => previous },
            after: { "status" => @note.status, "reason" => reason }
          )

          NotificationJob.perform_later(user_id: @note.user_id, action: "review", note_id: @note.id)
          render json: NoteSerializer.render_admin(@note.reload)
        end

        # POST /admin/reviews/batch —— 批量通过 / 驳回
        # 注意：参数名叫 operation，Rails 的 params[:action] 是控制器动作名
        def batch
          operation = params[:operation].to_s
          raise ForbiddenError, "不支持的批量操作" unless %w[approve reject].include?(operation)

          authorize!(operation == "approve" ? "content:review:approve" : "content:review:reject")

          ids = Array(params[:ids]).map(&:to_i).uniq
          raise ActionController::ParameterMissing, :ids if ids.empty?

          reason = params[:reason].to_s.strip
          raise ActionController::ParameterMissing, :reason if operation == "reject" && reason.blank?

          processed = 0
          skipped = 0
          errors = []
          target_status = operation == "approve" ? "published" : "rejected"

          Note.where(id: ids).find_each do |note|
            unless note.pending?
              skipped += 1
              next
            end

            begin
              previous = note.status
              note.update!(status: target_status)
              write_review(note, previous, target_status, action: operation,
                           reason: operation == "reject" ? reason : nil)
              write_audit_log(
                action: operation,
                target_type: "Note",
                target_id: note.id,
                target_label: note.title,
                before: { "status" => previous },
                after: { "status" => note.status, "reason" => reason.presence }
              )
              NotificationJob.perform_later(user_id: note.user_id, action: "review", note_id: note.id)
              processed += 1
            rescue StandardError => e
              errors << { id: note.id, message: e.message }
            end
          end

          render json: { processed: processed, skipped: skipped, errors: errors }
        end

        # GET /admin/reviews/stats —— 审核工作量统计
        def stats
          authorize!("content:review:list")

          mine = NoteReview.where(reviewer_id: current_user.id)
          team = NoteReview.where.not(reviewer_id: nil)
                           .joins(:reviewer)
                           .group("users.id", "users.name")
                           .count
                           .map { |(id, name), count| { id: id, name: name, processed: count } }
                           .sort_by { |row| -row[:processed] }
                           .first(10)

          render json: {
            mine: {
              today: mine.where("note_reviews.created_at >= ?", Time.current.beginning_of_day).count,
              total: mine.count,
              approved: mine.where(action: "approve").count,
              rejected: mine.where(action: "reject").count
            },
            team: team
          }
        end

        private

        # 权限前置校验：在 set_note 之前执行，保证无权限时统一 403
        def authorize_action!
          authorize!(ACTION_PERMISSIONS.fetch(action_name))
        end

        def set_note
          @note = Note.find(params[:id])
        end

        # 待审超过 SLA_HOURS 的内容 id 子查询
        def overdue_note_ids
          NoteReview
            .group(:note_id)
            .having("MAX(created_at) <= ?", SLA_HOURS.hours.ago)
            .select(:note_id)
        end

        def write_review(note, from_status, to_status, action:, reason: nil)
          NoteReview.create!(
            note: note,
            from_status: Note::STATUSES[from_status.to_sym],
            to_status: Note::STATUSES[to_status.to_sym],
            action: action,
            reviewer: current_user,
            reason: reason
          )
        end

        # 解析并校验排期时间：为空返回 nil；非法 / 过去时间直接渲染 422
        def parse_scheduled_at(value)
          return nil if value.blank?

          time = Time.zone.parse(value.to_s)
          return time if time && time > Time.current

          render_error(:unprocessable_content, "定时发布时间必须晚于当前时间")
          nil
        rescue ArgumentError, TypeError
          render_error(:unprocessable_content, "定时发布时间格式不正确")
          nil
        end
      end
    end
  end
end
