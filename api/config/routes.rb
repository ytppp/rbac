# 路由表：请求地址 -> 控制器方法的映射，全部挂在 /api/v1 前缀下。
Rails.application.routes.draw do
  # 容器健康检查：不鉴权，只验证进程与数据库连接
  get "health", to: "health#show"

  # API 文档：Swagger UI + openapi 描述文件；生产需显式设置 API_DOCS_ENABLED=true
  if Rails.env.development? || Rails.env.test? || ENV["API_DOCS_ENABLED"] == "true"
    mount Rswag::Ui::Engine => "/api-docs"
    mount Rswag::Api::Engine => "/api-docs"
  end

  namespace :api do
    namespace :v1 do
      post   "auth/login",  to: "auth#login"
      post   "auth/register", to: "auth#register"
      post   "auth/refresh", to: "auth#refresh"
      delete "auth/logout", to: "auth#logout"
      get    "auth/me",     to: "auth#me"
      # 后台两步验证：密码通过后凭挑战票据换正式 token
      post   "auth/otp/verify", to: "auth#otp_verify"
      # 后台 Passkey 登录：先取挑战，再用设备签名换 token
      post   "auth/passkey/options", to: "webauthn#authentication_options"
      post   "auth/passkey/verify",  to: "webauthn#authenticate"
      # 找回密码：申请重置邮件、用邮件里的 token 设置新密码
      post   "auth/password/forgot", to: "password_resets#create"
      post   "auth/password/reset",  to: "password_resets#update"

      get "menus", to: "menus#index"

      # 内容社区（app 模块）公开只读接口，无需登录
      resources :notes, only: %i[index show] do
        member do
          post   :like
          delete :unlike
          post   :favorite
          delete :unfavorite
        end
      end

      # 内容评论：列表公开，发布 / 删除 / 点赞需要登录
      get  "notes/:note_id/comments", to: "comments#index"
      post "notes/:note_id/comments", to: "comments#create"
      resources :comments, only: %i[destroy] do
        member do
          post   :like
          delete :unlike
        end
      end

      # 个人中心：我发布的 / 我的收藏 / 我点赞的
      get "me/notes",     to: "me#notes"
      get "me/favorites", to: "me#favorites"
      get "me/likes",     to: "me#likes"
      # 作者侧看自己内容的审核历史（脱敏显示审核人）
      get "me/notes/:id/reviews", to: "me#note_reviews"

      # 作者主页：公开
      get "authors/:id", to: "authors#show"

      # 内容标签：公开读取
      resources :tags, only: %i[index]
      # 频道：公开展示启用中的频道
      resources :channels, only: %i[index]

      # 举报与站内通知
      post  "notes/:id/reports", to: "reports#create"
      post  "comments/:id/reports", to: "reports#create_comment"
      get   "notifications", to: "notifications#index"
      patch "notifications/read_all", to: "notifications#read_all"
      patch "notifications/:id/read", to: "notifications#read"

      # 管理后台内容管理，需要 content:note:* 权限
      namespace :admin do
        # 首页数据看板
        get "dashboard/stats", to: "dashboard#stats"

        # 内容管理：作者默认只看到自己的，超管/审核看全部（后端强校验）
        resources :notes, only: %i[index create update destroy] do
          collection do
            # 批量下架 / 删除 / 改频道
            post :batch
          end
          member do
            # 提交审核：draft / rejected → pending
            post :submit
            # 作者撤回待审 → draft
            post :withdraw
            # 审核历史（审核侧看全量，前端传 is_reviewer 决定脱敏）
            get  :reviews, to: 'notes#reviews'
            # 推荐 / 置顶 / 加精
            patch :flags
          end
        end

        # 审核队列与操作：独立模块，需要 content:review:* 权限
        resources :reviews, only: %i[index show] do
          collection do
            post :batch
            get :stats
          end
          member do
            post :approve
            post :reject
          end
        end

        # 标签维护：需要 content:tag:* 权限
        resources :tags, only: %i[index create update destroy]
        # 频道管理：改名 / 排序 / 配图标 / 下线
        resources :channels, only: %i[index create update] do
          member do
            patch :status
          end
        end
        # 公告 / 站内信
        resources :announcements, only: %i[index create] do
          collection do
            get :users
          end
        end
        # 敏感词库
        resources :sensitive_words, only: %i[index create update destroy]
        # 举报处理：需要 content:report:* 权限
        resources :reports, only: %i[index update]
        # 操作审计日志：只读查询，需要 system:audit:list 权限
        resources :audit_logs, only: %i[index]
        # 运营数据导出：用户 / 内容 / 举报 CSV
        get "exports/users", to: "exports#users"
        get "exports/notes", to: "exports#notes"
        get "exports/reports", to: "exports#reports"
        # 内容详情页的多图上传 / 素材库
        resources :note_images, only: %i[index create] do
          collection do
            # 直传：先申请预签名地址，上传完成后 confirm 登记素材
            post :presign
            post :confirm
          end
        end
        # 批量删除素材：跳过被引用项
        delete "note_images/batch", to: "note_images#batch"
        # 删除素材：DELETE /api/v1/admin/note_images?id=... 或 ?url=...
        delete "note_images", to: "note_images#destroy"
      end

      resource :profile, only: %i[show update], controller: "profiles" do
        patch :password
        # 头像的上传 / 删除：POST /api/v1/profile/avatar、DELETE /api/v1/profile/avatar
        resource :avatar, only: %i[create destroy], controller: "avatars"
      end

      # 个人两步验证（TOTP）：开启、确认、关闭、重置恢复码
      post   "profile/otp/setup",          to: "otp#setup"
      post   "profile/otp/confirm",        to: "otp#confirm"
      delete "profile/otp",                to: "otp#destroy"
      post   "profile/otp/recovery_codes", to: "otp#recovery_codes"

      # 个人 Passkey：注册挑战、绑定、列表、解绑
      get    "profile/passkeys",         to: "webauthn#index"
      post   "profile/passkeys",         to: "webauthn#create"
      post   "profile/passkeys/options", to: "webauthn#registration_options"
      delete "profile/passkeys/:id",     to: "webauthn#destroy"

      # 登录设备管理：列表、下线其他全部设备、单设备下线
      get    "profile/sessions",     to: "sessions#index"
      delete "profile/sessions",     to: "sessions#destroy_others"
      delete "profile/sessions/:id", to: "sessions#destroy"

      # 最近安全活动时间线
      get    "profile/security_events", to: "profiles#security_events"

      resources :users, only: %i[index show create update destroy] do
        member do
          patch :status
          patch :password, action: :reset_password
          # 用户详情：发布、评论、被举报、登录记录
          get :profile
          # 封禁 / 解封 / 禁言 / 解除禁言
          patch :ban
          patch :unban
          patch :mute
          patch :unmute
          # 管理员重置某用户的两步验证（设备丢失兜底）
          patch "otp/reset", action: :reset_otp
        end
      end

      # 登录日志：需要 system:login_log:list 权限
      resources :login_logs, only: %i[index] do
        collection do
          # 异常登录一键标记已处理
          patch :handle_all
        end
        member do
          patch :handle
          # 下线该次登录对应的设备会话
          delete :session, action: :revoke_session
        end
      end

      resources :roles, only: %i[index show create update destroy] do
        collection do
          get :options
        end
      end

      resources :permissions, only: %i[index show create update destroy] do
        collection do
          get :options
        end
      end
    end
  end
end
