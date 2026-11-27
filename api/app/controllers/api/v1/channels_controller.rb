module Api
  module V1
    # 公开频道列表：只返回启用中的频道，按后台排序
    class ChannelsController < BaseController
      skip_before_action :authenticate_user!

      def index
        render json: {
          items: Channel.enabled_channels.sorted.map do |channel|
            { id: channel.id, name: channel.name, icon: channel.icon }
          end
        }
      end
    end
  end
end
