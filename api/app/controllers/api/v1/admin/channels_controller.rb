module Api
  module V1
    module Admin
      # 频道管理：改名 / 排序 / 配图标 / 下线
      class ChannelsController < Api::V1::BaseController
        def index
          authorize!("content:channel:list")

          channels = Channel.left_joins(:notes)
            .select("channels.*, COUNT(notes.id) AS notes_count")
            .group("channels.id")
            .sorted

          render json: { items: channels.map { |channel| channel_json(channel) } }
        end

        def create
          authorize!("content:channel:create")

          channel = Channel.new(channel_params)
          channel.save!
          write_audit_log(
            action: "create",
            target_type: "Channel",
            target_id: channel.id,
            target_label: channel.name,
            after: channel_snapshot(channel)
          )
          render json: channel_json(channel), status: :created
        end

        def update
          authorize!("content:channel:update")

          channel = Channel.find(params[:id])
          before = channel_snapshot(channel)
          channel.update!(channel_params)
          write_audit_log(
            action: "update",
            target_type: "Channel",
            target_id: channel.id,
            target_label: channel.name,
            before: before,
            after: channel_snapshot(channel)
          )
          render json: channel_json(channel.reload)
        end

        # PATCH /admin/channels/:id/status —— 上线 / 下线
        def status
          authorize!("content:channel:update")

          channel = Channel.find(params[:id])
          before = channel_snapshot(channel)
          channel.update!(status: params[:status])
          write_audit_log(
            action: "update",
            target_type: "Channel",
            target_id: channel.id,
            target_label: channel.name,
            before: before,
            after: channel_snapshot(channel)
          )
          render json: channel_json(channel.reload)
        end

        private

        def channel_params
          params.permit(:name, :icon, :sort)
        end

        def channel_json(channel)
          {
            id: channel.id,
            name: channel.name,
            icon: channel.icon,
            sort: channel.sort,
            status: channel.status,
            notes_count: channel[:notes_count] || channel.notes.count,
            created_at: channel.created_at.iso8601,
            updated_at: channel.updated_at.iso8601
          }
        end

        def channel_snapshot(channel)
          {
            "name" => channel.name,
            "icon" => channel.icon,
            "sort" => channel.sort,
            "status" => channel.status
          }
        end
      end
    end
  end
end
