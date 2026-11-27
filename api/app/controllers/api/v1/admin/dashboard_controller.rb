# 管理后台首页数据看板：核心指标 + 14 天趋势 + 运营健康度（审核 / 举报 / 频道分布）。
module Api
  module V1
    module Admin
      class DashboardController < Api::V1::BaseController
        # 待审超时阈值，与审核队列保持一致
        SLA_HOURS = ENV.fetch("REVIEW_SLA_HOURS", 24).to_i

        def stats
          authorize!("dashboard")

          since = 13.days.ago.beginning_of_day
          note_trend = Note.where(created_at: since..).group("date_trunc('day', created_at)").count
          like_trend = NoteLike.where(created_at: since..).group("date_trunc('day', created_at)").count
          review_trend = NoteReview.where(action: %w[approve reject], created_at: since..)
                                   .group("date_trunc('day', created_at)").count

          render json: {
            notes: {
              total: Note.count,
              published: Note.published.count,
              pending: Note.pending.count,
              draft: Note.draft.count,
              archived: Note.archived.count
            },
            # 内容状态分布：看板用横向条形图展示
            content_status: {
              draft: Note.draft.count,
              pending: Note.pending.count,
              published: Note.published.count,
              archived: Note.archived.count,
              rejected: Note.rejected.count
            },
            users: {
              total: User.count,
              new_this_week: User.where(created_at: 7.days.ago..).count
            },
            likes: NoteLike.count,
            comments: Comment.count,
            favorites: NoteFavorite.count,
            reports: {
              pending: Report.pending.count,
              resolved: Report.resolved.count,
              ignored: Report.ignored.count
            },
            # 审核健康度：今日处理量、近 30 天通过量、待审平均时长、超时数量
            review: {
              today: NoteReview.where(action: %w[approve reject], created_at: Time.current.all_day).count,
              approved_30d: NoteReview.where(action: "approve", created_at: 30.days.ago..).count,
              avg_pending_hours: average_pending_hours,
              overdue: Note.pending.where(id: overdue_note_ids).count
            },
            # 频道分布：已发布内容按频道聚合，取前 8
            channels: Note.published.group(:channel).count
                          .sort_by { |_, count| -count }
                          .first(8)
                          .map { |name, count| { name: name, count: count } },
            pending_reports: Report.pending.count,
            trend: build_trend(since, note_trend, like_trend, review_trend)
          }
        end

        private

        # 近 14 天按天聚合：内容新增 / 点赞新增 / 审核处理
        def build_trend(since, note_trend, like_trend, review_trend)
          (0..13).map do |offset|
            day = (since + offset.days).to_date
            {
              date: day.iso8601,
              notes: note_trend.select { |key, _| key.to_date == day }.values.sum,
              likes: like_trend.select { |key, _| key.to_date == day }.values.sum,
              reviewed: review_trend.select { |key, _| key.to_date == day }.values.sum
            }
          end
        end

        # 当前待审内容的平均等待时长（小时）
        def average_pending_hours
          pending_since = NoteReview.where(note_id: Note.pending.select(:id))
                                    .group(:note_id)
                                    .maximum(:created_at)
          return 0.0 if pending_since.empty?

          hours = pending_since.values.map { |time| (Time.current - time) / 1.hour }
          (hours.sum / hours.size).round(1)
        end

        # 待审超过 SLA_HOURS 的内容 id 子查询
        def overdue_note_ids
          NoteReview
            .group(:note_id)
            .having("MAX(created_at) <= ?", SLA_HOURS.hours.ago)
            .select(:note_id)
        end
      end
    end
  end
end
