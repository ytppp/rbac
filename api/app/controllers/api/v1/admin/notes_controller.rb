# 管理后台的内容管理接口（增删改查 + 提交/撤回 + 审核历史）。
# 核心规则：
#   - 默认所有内容作者只能看到、只能编辑自己的；
#   - 拥有 content:review:list 权限（审核模块入口）或超管才能看全部并绕过状态机；
#   - 内容永远不会「凭空」变成 published，必须经过审核；
#   - 作者可以编辑自己的草稿/待审/驳回/已发布内容，已下架内容只有审核视角能改；
#   - 任何人（含超级管理员）编辑已发布内容后都会回到待审，必须重新审核通过才能发布；
#   - 所有状态变更都写 note_reviews，前端按权限决定是否脱敏审核人姓名。
module Api
  module V1
    module Admin
      class NotesController < Api::V1::BaseController
        # 单个内容操作的权限码：先校验权限再加载内容，避免无权限时用 404 / 403 差异探测 id
        ACTION_PERMISSIONS = {
          "update" => "content:note:update",
          "destroy" => "content:note:delete",
          "submit" => "content:note:submit",
          "withdraw" => "content:note:withdraw",
          "flags" => "content:note:feature",
          "reviews" => "content:review:history"
        }.freeze

        before_action :authorize_action!, only: ACTION_PERMISSIONS.keys
        before_action :set_note, only: ACTION_PERMISSIONS.keys

        def index
          authorize!("content:note:list")

          scope = Note.search(params[:keyword]).in_channel(params[:channel])
          scope = scope.where(status: params[:status]) if params[:status].present?
          # 默认只看自己的；审核权限/超管才能看全部
          scope = scope.where(user_id: current_user.id) unless has_review_privilege?
          paginated = paginate(scope.sorted.includes(:tags))

          render json: {
            items: NoteSerializer.render_admin_collection(paginated),
            # 后台表单需要全部频道（含暂无内容的频道），便于新建内容时选择
            channels: [Note::ALL_CHANNEL] + Channel.sorted.pluck(:name),
            meta: pagination_meta(paginated)
          }
        end

        def create
          authorize!("content:note:create")

          note = Note.new(SensitiveWordFilter.filter_note_attributes(note_params).with_indifferent_access)
          note.user = current_user
          note.author_name = current_user.name
          # 新建一律从草稿起，避免任何绕过审核直接上线的口子
          note.status = "draft"
          note.save!
          sync_tags(note, params[:tags])
          # 审核时间线等作者真正点「提交审核」时再写；create 本身不算状态流转
          write_audit_log(
            action: "create",
            target_type: "Note",
            target_id: note.id,
            target_label: note.title,
            after: note_audit_snapshot(note)
          )
          render json: NoteSerializer.render_admin(note.reload), status: :created
        end

        def update
          # 归属校验：非作者且非审核视角 → 403
          raise ForbiddenError, "无权限修改他人发布的内容" unless editable_by?(@note)

          previous_status = @note.status
          before = note_audit_snapshot(@note)
          new_status = params[:status].presence
          updates = SensitiveWordFilter
            .filter_note_attributes(note_params.except(:status))
            .with_indifferent_access
          # 排期时间：只有进入 / 调整 scheduled 时才会写入
          scheduled_time = parse_scheduled_at(params[:scheduled_at])
          return if performed?

          # 作者主动选择「保存为草稿」：已发布内容直接转草稿，暂停线上展示，不进入待审
          save_as_draft = params[:save_as_draft].to_s == "true"
          if save_as_draft
            raise ForbiddenError, "只有作者本人可以把已发布内容保存为草稿" unless @note.user_id == current_user.id
            raise ForbiddenError, "只有已发布内容才能转为草稿" unless previous_status == "published"
          end

          # 管理员显式指定了不同的状态
          explicit_status_change = !save_as_draft && new_status.present? && new_status != previous_status
          # 任何人修改已发布 / 已排期内容 → 自动打回待审，必须重新走审核流程（超管也不例外）
          content_edited = note_changed?(updates, params[:tags])
          auto_repending = !save_as_draft && !explicit_status_change &&
                           %w[published scheduled].include?(previous_status) && content_edited

          if explicit_status_change
            # 显式改状态：只有审核视角能做，且必须写入审核流水
            authorize!("content:review:list")
            updates[:status] = new_status

            # 作者改自己的内容但指定了不同状态：拦下来
            if @note.user_id == current_user.id && !has_review_privilege?
              raise ForbiddenError, "作者不能手动修改审核状态，请走提交/撤回入口"
            end

            if new_status == "scheduled"
              if scheduled_time.nil?
                return render_error(:unprocessable_content, "定时发布必须选择晚于当前时间的发布时间")
              end

              updates[:scheduled_at] = scheduled_time
            elsif previous_status == "scheduled" || scheduled_time.present?
              # 离开排期态：清空排期时间，旧任务会因状态不符自动空跑
              updates[:scheduled_at] = nil
            end
          elsif save_as_draft
            updates[:status] = "draft"
          elsif auto_repending
            updates[:status] = "pending"
            updates[:scheduled_at] = nil if previous_status == "scheduled"
          end

          status_changed = updates[:status].present? && updates[:status] != previous_status
          # 状态仍为 scheduled、只调整发布时间
          rescheduled = !status_changed && previous_status == "scheduled" &&
                        updates[:status].blank? && scheduled_time.present?
          updates[:scheduled_at] = scheduled_time if rescheduled

          if status_changed
            review_action =
              if save_as_draft
                "save_draft"
              elsif auto_repending
                "auto_pending"
              else
                action_for_manual_change(previous_status, updates[:status])
              end
            review_reason =
              if save_as_draft
                "作者将已发布内容保存为草稿，暂停线上展示"
              elsif auto_repending && previous_status == "scheduled"
                "已排期内容被修改，系统自动打回待审并取消原排期"
              elsif auto_repending
                "内容已修改，系统自动打回待审"
              else
                params[:reason].presence || "管理员手动将状态从 #{previous_status} 调整为 #{updates[:status]}"
              end
          elsif rescheduled
            review_action = "schedule_publish"
            review_reason = "管理员将定时发布时间调整为 #{scheduled_time.strftime('%Y-%m-%d %H:%M')}"
          end

          # 内容、审核流水、审计日志要么一起成功，要么一起回滚，避免半写入
          Note.transaction do
            @note.update!(updates)
            sync_tags(@note, params[:tags])

            if status_changed
              review!(
                @note,
                previous_status,
                updates[:status],
                action: review_action,
                reviewer: (auto_repending ? nil : current_user),
                reason: review_reason
              )
            end

            # 审计日志：状态流转用对应的审核动作，改排期记定时发布，普通编辑记 update
            write_audit_log(
              action: status_changed ? review_action : (rescheduled ? review_action : "update"),
              target_type: "Note",
              target_id: @note.id,
              target_label: @note.title,
              before: before,
              after: note_audit_snapshot(@note)
            )
          end

          # 进入 / 调整排期后重新入队，确保新时间生效
          if @note.scheduled? && (status_changed || rescheduled)
            NotePublishJob.set(wait_until: @note.scheduled_at).perform_later(@note.id)
          end

          # 通过/下架/重新发布/排期时通知作者（事务提交后再入队）
          notify_review(@note, previous_status) if status_changed

          render json: NoteSerializer.render_admin(@note.reload)
        end

        def destroy
          raise ForbiddenError, "无权限删除他人发布的内容" unless deletable_by?(@note)

          target_id = @note.id
          target_label = @note.title
          before = note_audit_snapshot(@note)
          @note.destroy!
          write_audit_log(
            action: "delete",
            target_type: "Note",
            target_id: target_id,
            target_label: target_label,
            before: before
          )
          render json: { message: "删除成功" }
        end

        # POST /admin/notes/:id/submit —— 草稿/驳回 → 待审
        def submit
          raise ForbiddenError, "只能提交自己发布的内容" unless @note.user_id == current_user.id

          allowed = %w[draft rejected]
          raise ForbiddenError, "当前状态 #{@note.status} 不允许提交审核" unless allowed.include?(@note.status)

          previous = @note.status
          @note.update!(status: "pending")
          review!(@note, previous, "pending", action: "submit", reviewer: current_user)
          write_audit_log(
            action: "submit",
            target_type: "Note",
            target_id: @note.id,
            target_label: @note.title,
            before: { "status" => previous },
            after: { "status" => @note.status }
          )

          render json: NoteSerializer.render_admin(@note.reload)
        end

        # POST /admin/notes/:id/withdraw —— 待审 → 草稿（作者撤回）
        def withdraw
          raise ForbiddenError, "只能撤回自己发布的内容" unless @note.user_id == current_user.id

          raise ForbiddenError, "只有待审状态才能撤回" unless @note.pending?

          previous = @note.status
          @note.update!(status: "draft")
          review!(@note, previous, "draft", action: "withdraw", reviewer: current_user)
          write_audit_log(
            action: "withdraw",
            target_type: "Note",
            target_id: @note.id,
            target_label: @note.title,
            before: { "status" => previous },
            after: { "status" => @note.status }
          )

          render json: NoteSerializer.render_admin(@note.reload)
        end

        # PATCH /admin/notes/:id/flags —— 推荐 / 置顶 / 加精
        def flags
          updates = params.permit(:pinned, :recommended, :featured).to_h
          raise ActionController::ParameterMissing, :flag if updates.empty?

          before = note_audit_snapshot(@note)
          @note.update!(updates)
          write_audit_log(
            action: "flag",
            target_type: "Note",
            target_id: @note.id,
            target_label: @note.title,
            before: before,
            after: note_audit_snapshot(@note.reload)
          )

          render json: NoteSerializer.render_admin(@note.reload)
        end

        # GET /admin/notes/:id/reviews —— 审核历史时间线
        def reviews
          # 归属校验：审核视角看全部；作者永远能看自己内容的审核历史——**跟内容当前状态无关**
          # 注意：这里不能用 editable_by?，因为 editable_by 包含了"published/archived 态作者不能编辑"
          # 的规则，而看历史≠编辑
          unless has_review_privilege? || @note.user_id == current_user.id
            raise ForbiddenError, "无权限查看他人内容的审核历史"
          end

          items = @note.note_reviews.timeline.map do |r|
            {
              id: r.id,
              action: r.action,
              from_status: Note::STATUSES.key(r.from_status),
              to_status: Note::STATUSES.key(r.to_status),
              reason: r.reason,
              # 脱敏规则：
              #   审核视角 → 全真实名；
              #   否则：reviewer 是当前用户自己 → 真实名，是别人（审核员）→ 脱敏
              reviewer_display: reviewer_display_for(r),
              created_at: r.created_at.iso8601
            }
          end

          render json: { items: items }
        end

        # POST /admin/notes/batch —— 批量下架 / 删除 / 改频道
        # 注意：参数名叫 operation，Rails 的 params[:action] 是控制器动作名
        def batch
          operation = params[:operation].to_s
          raise ForbiddenError, "不支持的批量操作" unless %w[archive delete channel].include?(operation)

          case operation
          when "archive", "channel"
            authorize!("content:note:update", "content:review:list")
          when "delete"
            authorize!("content:note:delete")
          end

          ids = Array(params[:ids]).map(&:to_i).uniq
          raise ActionController::ParameterMissing, :ids if ids.empty?

          channel = params[:channel].to_s.strip
          raise ActionController::ParameterMissing, :channel if operation == "channel" && channel.blank?

          processed = 0
          skipped = 0
          errors = []

          Note.where(id: ids).find_each do |note|
            if operation == "archive" && note.archived?
              skipped += 1
              next
            end
            if operation == "delete" && !deletable_by?(note)
              skipped += 1
              next
            end
            if operation == "channel" && note.channel == channel
              skipped += 1
              next
            end

            begin
              before = note_audit_snapshot(note)

              case operation
              when "archive"
                previous = note.status
                note.update!(status: "archived")
                review!(note, previous, "archived", action: "archive", reviewer: current_user)
                notify_review(note, previous)
                write_audit_log(
                  action: "archive",
                  target_type: "Note",
                  target_id: note.id,
                  target_label: note.title,
                  before: before,
                  after: note_audit_snapshot(note)
                )
              when "channel"
                note.update!(channel: channel)
                write_audit_log(
                  action: "update",
                  target_type: "Note",
                  target_id: note.id,
                  target_label: note.title,
                  before: before,
                  after: note_audit_snapshot(note)
                )
              when "delete"
                target_id = note.id
                target_label = note.title
                note.destroy!
                write_audit_log(
                  action: "delete",
                  target_type: "Note",
                  target_id: target_id,
                  target_label: target_label,
                  before: before
                )
              end

              processed += 1
            rescue StandardError => e
              errors << { id: note.id, message: e.message }
            end
          end

          render json: { processed: processed, skipped: skipped, errors: errors }
        end

        private

        # 权限前置校验：在 set_note 之前执行，保证无权限时统一 403
        def authorize_action!
          authorize!(ACTION_PERMISSIONS.fetch(action_name))
        end

        def set_note
          @note = Note.find(params[:id])
        end

        # 每条流水的 reviewer 显示名：
        #   审核视角 → 全真实名（审核员自己的名字不会在审核队列里脱敏）
        #   普通注册用户：reviewer 是自己 → 真名；是别人（审核员）→ 脱敏
        def reviewer_display_for(review)
          return "系统" if review.reviewer.nil?
          return review.reviewer.name if has_review_privilege?
          return review.reviewer.name if review.reviewer == current_user

          "审核员 #{review.reviewer.id % 9 + 1}"
        end

        # 是否拥有审核视角：能看全部内容并绕过部分状态机。
        # 判定用 content:review:list（审核模块入口），不再是 content:note:review。
        def has_review_privilege?
          current_user.super_admin? || granted_codes.include?("content:review:list")
        end

        # 归属 + 状态机联合判定：谁能编辑这条内容
        def editable_by?(note)
          return true if has_review_privilege?

          return false unless note.user_id == current_user.id
          # 作者可以继续维护自己已发布的内容；已下架是处罚态，只有审核视角能改
          return false if note.status == "archived"

          true
        end

        # 归属 + 状态机联合判定：谁能删除这条内容
        def deletable_by?(note)
          return true if has_review_privilege?

          return false unless note.user_id == current_user.id
          # 作者不能删除 archived（强制下架）的内容，防止把处罚结果抹掉
          return false if note.archived?

          true
        end

        # 判断本次提交是否真的改了内容（含标签），避免无改动保存也触发重审
        def note_changed?(updates, tag_names)
          raw = updates.respond_to?(:to_unsafe_h) ? updates.to_unsafe_h : updates.to_h
          fields_changed = raw.any? do |key, value|
            normalize_value(@note.public_send(key)) != normalize_value(value)
          end
          tags_changed = !tag_names.nil? && Array(tag_names).map(&:to_s).sort != @note.tags.map(&:name).sort

          fields_changed || tags_changed
        end

        # 把 Hash / Parameters / 数组递归转成可稳定比较的结构，忽略 key 顺序
        def normalize_value(value)
          case value
          when ActionController::Parameters
            normalize_value(value.to_unsafe_h)
          when Hash
            value.to_h.map { |key, item| [ key.to_s, normalize_value(item) ] }.sort.to_h
          when Array
            value.map { |item| normalize_value(item) }
          else
            value
          end
        end

        # 根据状态流转选择审核流水的 action
        def action_for_manual_change(from, to)
          return "reject" if to == "rejected"
          return "approve" if to == "scheduled" && %w[draft rejected pending].include?(from)
          return "approve" if to == "published" && %w[draft rejected pending].include?(from)
          return "schedule_publish" if from == "scheduled" && to == "published"
          return "unschedule" if from == "scheduled" && %w[pending draft].include?(to)
          return "archive" if from == "published" && to == "archived"

          return "restore" if from == "archived" && to == "published"

          "force_publish"
        end

        # 写一条审核流水，from_status/to_status 存整数避免历史歧义
        def review!(note, from_status, to_status, action:, reviewer:, reason: nil)
          NoteReview.create!(
            note: note,
            from_status: from_status ? Note::STATUSES[from_status.to_sym] : nil,
            to_status: Note::STATUSES[to_status.to_sym],
            action: action,
            reviewer: reviewer,
            reason: reason
          )
        end

        # 审计快照：内容的核心运营字段
        def note_audit_snapshot(note)
          {
            "title" => note.title,
            "channel" => note.channel,
            "sort" => note.sort,
            "pinned" => note.pinned,
            "recommended" => note.recommended,
            "featured" => note.featured,
            "status" => note.status,
            "scheduled_at" => note.scheduled_at&.iso8601
          }
        end

        def sync_tags(note, names)
          return if names.nil?

          cleaned = Array(names).map { |name| name.to_s.strip }.reject(&:empty?).uniq.first(10)
          note.tags = cleaned.map { |name| Tag.find_or_create_by!(name: name) }
        end

        def notify_review(note, previous_status)
          return unless %w[published archived scheduled].include?(note.status)
          return if previous_status == note.status

          NotificationJob.perform_later(user_id: note.user_id, action: "review", note_id: note.id)
        end

        # 解析排期时间：为空返回 nil，非法 / 过去时间直接渲染 422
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

        def note_params
          params.permit(
            :title, :cover_url, :cover_ratio, :avatar_color, :channel, :sort, :content,
            sections: [
              :type, :duration, :completed, :title, :content,
              { images: [] },
              { origin: %i[lng lat name] },
              { destination: %i[lng lat name] }
            ]
          )
        end
      end
    end
  end
end
