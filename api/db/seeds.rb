# 初始化数据脚本（种子数据），容器启动时由 docker/entrypoint.sh 调用。
# 使用 find_or_initialize_by + save!，幂等：重复执行不会产生重复记录。

# ---------- 权限树 ----------
PERMISSION_TREE = [
  {
    name: "首页",
    code: "dashboard",
    type: :menu,
    path: "/dashboard",
    component: "dashboard/index",
    icon: "Odometer",
    sort: 1,
    children: []
  },
  {
    name: "系统管理",
    code: "system",
    type: :menu,
    path: "/system",
    component: nil,
    icon: "Setting",
    sort: 90,
    children: [
      {
        name: "用户管理",
        code: "system:user",
        type: :menu,
        path: "/system/user",
        component: "system/user/index",
        icon: "User",
        sort: 1,
        children: [
          # 按钮级权限：既控制前端显隐，也是后端 authorize! 的依据
          { name: "查询用户", code: "system:user:list", type: :button, sort: 1 },
          { name: "新增用户", code: "system:user:create", type: :button, sort: 2 },
          { name: "编辑用户", code: "system:user:update", type: :button, sort: 3 },
          { name: "删除用户", code: "system:user:delete", type: :button, sort: 4 }
        ]
      },
      {
        name: "角色管理",
        code: "system:role",
        type: :menu,
        path: "/system/role",
        component: "system/role/index",
        icon: "UserFilled",
        sort: 2,
        children: [
          { name: "查询角色", code: "system:role:list", type: :button, sort: 1 },
          { name: "新增角色", code: "system:role:create", type: :button, sort: 2 },
          { name: "编辑角色", code: "system:role:update", type: :button, sort: 3 },
          { name: "删除角色", code: "system:role:delete", type: :button, sort: 4 }
        ]
      },
      {
        name: "权限管理",
        code: "system:permission",
        type: :menu,
        path: "/system/permission",
        component: "system/permission/index",
        icon: "Menu",
        sort: 3,
        children: [
          { name: "查询权限", code: "system:permission:list", type: :button, sort: 1 },
          { name: "新增权限", code: "system:permission:create", type: :button, sort: 2 },
          { name: "编辑权限", code: "system:permission:update", type: :button, sort: 3 },
          { name: "删除权限", code: "system:permission:delete", type: :button, sort: 4 }
        ]
      },
      {
        # 公告 / 站内信：全员公告或指定用户消息
        name: "公告/站内信",
        code: "system:message",
        type: :menu,
        path: "/system/message",
        component: "system/message/index",
        icon: "Message",
        sort: 4,
        children: [
          { name: "查询公告", code: "system:message:list", type: :button, sort: 1 },
          { name: "发送消息", code: "system:message:send", type: :button, sort: 2 }
        ]
      },
      {
        # 敏感词库：命中后内容/评论自动替换
        name: "敏感词",
        code: "system:sensitive_word",
        type: :menu,
        path: "/system/sensitive-word",
        component: "system/sensitive-word/index",
        icon: "Filter",
        sort: 5,
        children: [
          { name: "查询敏感词", code: "system:sensitive_word:list", type: :button, sort: 1 },
          { name: "新增敏感词", code: "system:sensitive_word:create", type: :button, sort: 2 },
          { name: "编辑敏感词", code: "system:sensitive_word:update", type: :button, sort: 3 },
          { name: "删除敏感词", code: "system:sensitive_word:delete", type: :button, sort: 4 }
        ]
      },
      {
        # 操作审计日志：记录后台写操作，便于追溯
        name: "操作日志",
        code: "system:audit",
        type: :menu,
        path: "/system/audit",
        component: "system/audit/index",
        icon: "Tickets",
        sort: 4,
        children: [
          { name: "查询日志", code: "system:audit:list", type: :button, sort: 1 }
        ]
      },
      {
        # 登录日志：成功 / 失败与异常登录标记
        name: "登录日志",
        code: "system:login_log",
        type: :menu,
        path: "/system/login-log",
        component: "system/login-log/index",
        icon: "Document",
        sort: 6,
        children: [
          { name: "查询登录日志", code: "system:login_log:list", type: :button, sort: 1 }
        ]
      }
    ]
  },
  {
    # 内容管理：管理 app 首页瀑布流卡片（notes 表）
    name: "内容管理",
    code: "content",
    type: :menu,
    path: "/content",
    component: nil,
    icon: "Picture",
    sort: 80,
    children: [
      {
        name: "内容列表",
        code: "content:note",
        type: :menu,
        path: "/content/note",
        component: "content/note/index",
        icon: "Document",
        sort: 1,
        children: [
          { name: "查询内容", code: "content:note:list", type: :button, sort: 1 },
          { name: "新增内容", code: "content:note:create", type: :button, sort: 2 },
          { name: "编辑内容", code: "content:note:update", type: :button, sort: 3 },
          { name: "删除内容", code: "content:note:delete", type: :button, sort: 4 },
          # 作者提交/撤回自己的内容，不属审核动作
          { name: "提交审核", code: "content:note:submit", type: :button, sort: 5 },
          { name: "撤回内容", code: "content:note:withdraw", type: :button, sort: 6 },
          # 运营标记：推荐 / 置顶 / 加精
          { name: "运营标记", code: "content:note:feature", type: :button, sort: 7 }
        ]
      },
      {
        # 频道独立维护：改名 / 排序 / 配图标 / 下线
        name: "频道管理",
        code: "content:channel",
        type: :menu,
        path: "/content/channel",
        component: "content/channel/index",
        icon: "Grid",
        sort: 4,
        children: [
          { name: "查询频道", code: "content:channel:list", type: :button, sort: 1 },
          { name: "新增频道", code: "content:channel:create", type: :button, sort: 2 },
          { name: "编辑频道", code: "content:channel:update", type: :button, sort: 3 }
        ]
      },
      {
        # 审核模块：独立于内容管理，只有审核视角的用户才有入口
        name: "审核管理",
        code: "content:review",
        type: :menu,
        path: "/content/review",
        component: "content/review/index",
        icon: "CircleCheck",
        sort: 2,
        children: [
          { name: "审核队列", code: "content:review:list", type: :button, sort: 1 },
          { name: "审核通过", code: "content:review:approve", type: :button, sort: 2 },
          { name: "审核驳回", code: "content:review:reject", type: :button, sort: 3 },
          { name: "审核历史", code: "content:review:history", type: :button, sort: 4 }
        ]
      },
      {
        # 标签维护：用户在发布内容时可创建标签，管理员在这里改名 / 排序 / 删除
        name: "标签管理",
        code: "content:tag",
        type: :menu,
        path: "/content/tag",
        component: "content/tag/index",
        icon: "PriceTag",
        sort: 2,
        children: [
          { name: "查询标签", code: "content:tag:list", type: :button, sort: 1 },
          { name: "新增标签", code: "content:tag:create", type: :button, sort: 2 },
          { name: "编辑标签", code: "content:tag:update", type: :button, sort: 3 },
          { name: "删除标签", code: "content:tag:delete", type: :button, sort: 4 }
        ]
      },
      {
        # 举报处理：用户举报内容后进入待处理队列
        name: "举报管理",
        code: "content:report",
        type: :menu,
        path: "/content/report",
        component: "content/report/index",
        icon: "Warning",
        sort: 3,
        children: [
          { name: "查询举报", code: "content:report:list", type: :button, sort: 1 },
          { name: "处理举报", code: "content:report:handle", type: :button, sort: 2 }
        ]
      },
      {
        # 素材库：管理详情页上传的图片，避免重复上传与无效文件堆积
        name: "素材库",
        code: "content:media",
        type: :menu,
        path: "/content/media",
        component: "content/media/index",
        icon: "PictureFilled",
        sort: 4,
        children: [
          { name: "查询素材", code: "content:media:list", type: :button, sort: 1 },
          { name: "删除素材", code: "content:media:delete", type: :button, sort: 2 }
        ]
      }
    ]
  }
].freeze

def seed_permissions(nodes, parent = nil)
  nodes.each do |node|
    permission = Permission.find_or_initialize_by(code: node[:code])
    permission.assign_attributes(
      name: node[:name],
      type: node[:type] || :menu,
      parent: parent,
      path: node[:path],
      component: node[:component],
      icon: node[:icon],
      sort: node[:sort] || 0,
      status: :enabled
    )
    permission.save!
    seed_permissions(node[:children] || [], permission)
  end
end

# 删掉已经废弃的旧权限码（升级脚本）
Permission.find_by(code: "content:note:review")&.destroy!

seed_permissions(PERMISSION_TREE)

all_permission_ids = Permission.pluck(:id)

# ---------- 角色 ----------
# 超管会跳过权限校验，但仍全量授权，保证角色页的权限清单完整
super_admin = Role.find_or_initialize_by(code: Role::SUPER_ADMIN_CODE)
super_admin.assign_attributes(
  name: "超级管理员",
  description: "拥有全部权限，且不受权限校验限制（内置角色）",
  status: :enabled,
  built_in: true
)
super_admin.save!
super_admin.permission_ids = all_permission_ids

# 故意不给 user:delete，用于演示不同角色的按钮差异
user_manager_codes = %w[
  dashboard
  system
  system:user system:user:list system:user:create system:user:update
]
user_manager = Role.find_or_initialize_by(code: "user_manager")
user_manager.assign_attributes(
  name: "用户管理员",
  description: "仅可查看、新增、编辑用户，无法删除用户与调整角色权限",
  status: :enabled,
  built_in: false
)
user_manager.save!
user_manager.permission_ids = Permission.where(code: user_manager_codes).pluck(:id)

# 只读访客：只能看列表
viewer = Role.find_or_initialize_by(code: "viewer")
viewer.assign_attributes(
  name: "只读访客",
  description: "仅可查看仪表盘与系统管理下的列表数据",
  status: :enabled,
  built_in: false
)
viewer.save!
viewer.permission_ids = Permission.where(
  code: %w[dashboard system system:user system:user:list system:role system:role:list]
).pluck(:id)

# 内容社区注册用户：后台只看首页 + 内容管理（自己的内容），能提交审核/撤回
registered_user = Role.find_or_initialize_by(code: Role::REGISTERED_USER_CODE)
registered_user.assign_attributes(
  name: "注册用户",
  description: "从内容社区注册的用户，仅可进入后台首页与内容管理（仅自己的内容）",
  status: :enabled,
  built_in: true
)
registered_user.save!
registered_user.permission_ids = Permission.where(
  code: %w[
    dashboard
    content content:note
    content:note:list content:note:create content:note:update content:note:delete
    content:note:submit content:note:withdraw
    content:review:history
  ]
).pluck(:id)

# 内容审核员：独立角色，只进审核模块处理队列，不进内容管理页。
# 仍然保留 content:note:list 按钮权限（审核历史弹层 API 会用），
# 但**去掉 content:note 菜单节点**——菜单树不渲染就不会出现入口。
reviewer = Role.find_or_initialize_by(code: "reviewer")
reviewer.assign_attributes(
  name: "内容审核员",
  description: "审核内容的专属角色，仅可进入审核模块处理待审队列与查看审核历史",
  status: :enabled,
  built_in: true
)
reviewer.save!
reviewer.permission_ids = Permission.where(
  code: %w[
    dashboard
    content content:review content:review:list content:review:approve content:review:reject content:review:history
  ]
).pluck(:id)

# ---------- 账号 ----------
# 生产环境不内置默认口令：密码只能由 ADMIN_PASSWORD / MANAGER_PASSWORD 提供，
# 没提供就跳过创建并提示，避免「上线即带弱口令超管」。
DEFAULT_ACCOUNTS = [
  {
    role: super_admin,
    name: "超级管理员",
    email_env: "ADMIN_EMAIL",
    email_default: "admin@example.com",
    password_env: "ADMIN_PASSWORD",
    password_default: "Admin@123456"
  },
  {
    role: user_manager,
    name: "用户管理员",
    email_env: "MANAGER_EMAIL",
    email_default: "manager@example.com",
    password_env: "MANAGER_PASSWORD",
    password_default: "Manager@123456"
  }
].freeze

def seed_account(spec)
  email = ENV.fetch(spec[:email_env]) { spec[:email_default] }
  # 开发/测试用固定口令方便登录；生产必须显式提供，否则跳过该账号
  password = ENV[spec[:password_env]].presence ||
             (Rails.env.production? ? nil : spec[:password_default])

  if password.nil?
    puts "跳过账号 #{email}：未设置 #{spec[:password_env]}（生产不提供默认口令）"
    return
  end

  user = User.find_or_initialize_by(email: email)
  user.assign_attributes(name: spec[:name], status: :enabled)
  # 仅在新建时设密码：密码哈希不可逆，重设会覆盖用户已改过的密码
  user.password = password if user.new_record?
  user.save!
  user.role_ids = [ spec[:role].id ] if user.user_roles.empty?
  puts "账号就绪：#{email}"
end

DEFAULT_ACCOUNTS.each { |spec| seed_account(spec) }

puts "权限初始化完成：#{Permission.count} 个权限节点 / #{Role.count} 个角色 / #{User.count} 个账号"

# ---------- 内容社区（app 模块）----------
# 演示内容只在开发/测试灌入；生产要的是干净库，确有需要时显式设置 SEED_DEMO_CONTENT=true
def demo_content?
  !Rails.env.production? || ENV["SEED_DEMO_CONTENT"] == "true"
end

# 封面由文生图服务按提示词生成，可用 IMAGE_API_BASE 覆盖
note_image_api = ENV.fetch("IMAGE_API_BASE", "https://trae-api-cn.mchost.guru/api/ide/v1/text_to_image")

# 各尺寸对应的宽高比；整数相除结果为 0，必须写成浮点
note_cover_ratios = {
  "square_hd" => 1.0,
  "square" => 1.0,
  "portrait_4_3" => 3.0 / 4,
  "portrait_16_9" => 9.0 / 16,
  "landscape_4_3" => 4.0 / 3,
  "landscape_16_9" => 16.0 / 9
}.freeze

# 头像底色，按下标循环取用
note_avatar_colors = %w[#ff6b6b #f7a072 #f2b705 #06d6a0 #4cc9f0 #7b6cf6 #ef7bb0 #8ac926].freeze

note_seeds = [
  {
    title: "夏日清爽穿搭｜白衬衫 + 直筒牛仔，通勤也能很松弛",
    prompt: "young woman wearing white linen shirt and light blue straight jeans, urban street, natural daylight, minimalist aesthetic, full body shot",
    size: "portrait_4_3",
    author: "穿搭日记",
    likes: 12000,
    channel: "穿搭"
  },
  {
    title: "一人食的仪式感：番茄意面配牛油果沙拉",
    prompt: "home made tomato pasta with avocado salad on ceramic plate, warm lamp light, top down flat lay food photography",
    size: "square_hd",
    author: "食光记",
    likes: 8632,
    channel: "美食"
  },
  {
    title: "通勤妆 10 分钟搞定｜三步出门不慌张",
    prompt: "makeup brushes and eyeshadow palette on marble vanity, soft morning light, clean beauty flat lay",
    size: "portrait_16_9",
    author: "momo",
    likes: 4521,
    channel: "彩妆"
  },
  {
    title: "周末去露营｜天幕一搭，夏天就慢下来了",
    prompt: "camping tent and tarp on green meadow at golden hour, mountains in background, cozy outdoor lifestyle",
    size: "landscape_4_3",
    author: "山野拾光",
    likes: 23140,
    channel: "旅行"
  },
  {
    title: "出租屋改造｜2000 块把客厅换了个气质",
    prompt: "small apartment living room with oak bookshelf and green plants, warm indoor lighting, scandinavian style",
    size: "portrait_4_3",
    author: "木木子",
    likes: 9807,
    channel: "家居"
  },
  {
    title: "健身打卡 Day 30｜坚持一个月真实变化",
    prompt: "dumbbells and yoga mat in a bright modern gym, cool tone, fitness lifestyle photography",
    size: "square_hd",
    author: "健身教练Leo",
    likes: 6754,
    channel: "健身"
  },
  {
    title: "秋日复古穿搭｜卡其风衣配马丁靴真的显高",
    prompt: "autumn retro outfit, khaki trench coat and dark boots, falling leaves on city street, film photography",
    size: "portrait_16_9",
    author: "半夏",
    likes: 15420,
    channel: "穿搭"
  },
  {
    title: "自制生椰拿铁｜比外面买的还香",
    prompt: "iced coconut latte in tall glass with layered milk and coffee, wooden table, soft daylight",
    size: "portrait_4_3",
    author: "咖啡因依赖",
    likes: 7390,
    channel: "美食"
  },
  {
    title: "打工人的 5 分钟早餐｜三明治 + 热美式",
    prompt: "breakfast sandwich and hot americano on window side table, early morning light, cozy minimal",
    size: "landscape_4_3",
    author: "一只柚子",
    likes: 3120,
    channel: "美食"
  },
  {
    title: "海边小城散步｜慢下来的三天",
    prompt: "white washed houses and blue sea in a small mediterranean coastal town, bright sunny day, travel photography",
    size: "portrait_4_3",
    author: "旅行的意义",
    likes: 19870,
    channel: "旅行"
  },
  {
    title: "护肤空瓶记｜这几瓶是真的会回购",
    prompt: "minimal skincare bottles arranged on white surface, soft shadow, clean product photography",
    size: "square_hd",
    author: "元气少女",
    likes: 5643,
    channel: "彩妆"
  },
  {
    title: "治愈系书单｜适合睡前读的 5 本",
    prompt: "open book and a cup of tea on a wooden desk, cozy afternoon light, reading corner",
    size: "portrait_16_9",
    author: "猫与旧书",
    likes: 8210,
    channel: "读书"
  },
  {
    title: "山间民宿｜推窗就是云海，值了",
    prompt: "mountain guesthouse with floor to ceiling window overlooking sea of clouds and forest, early morning",
    size: "landscape_4_3",
    author: "城市漫游者",
    likes: 26730,
    channel: "旅行"
  },
  {
    title: "猫咪的午后｜阳光是最好的滤镜",
    prompt: "orange tabby cat napping on a rug in warm afternoon sunlight, cozy home interior",
    size: "square_hd",
    author: "甜甜圈",
    likes: 34120,
    channel: "萌宠"
  },
  {
    title: "平价好物｜帆布包和墨镜，出门百搭",
    prompt: "canvas tote bag and sunglasses flat lay on beige background, minimalist product styling",
    size: "portrait_4_3",
    author: "极简主义",
    likes: 4108,
    channel: "好物"
  },
  {
    title: "露营烧烤｜夜里那点炭火和灯光",
    prompt: "barbecue skewers over charcoal fire with camping lantern at night, warm glow, outdoor camping",
    size: "portrait_16_9",
    author: "阿哲",
    likes: 11250,
    channel: "美食"
  },
  {
    title: "北欧风客厅｜灰色沙发这样搭最舒服",
    prompt: "nordic living room with grey sofa and geometric rug, bright airy space, interior design",
    size: "landscape_4_3",
    author: "慢生活研究所",
    likes: 9034,
    channel: "家居"
  },
  {
    title: "手冲咖啡教程｜注水这一步决定了风味",
    prompt: "pouring hot water from gooseneck kettle over coffee dripper, steam rising, dark moody background",
    size: "portrait_4_3",
    author: "小鹿的日常",
    likes: 6285,
    channel: "美食"
  }
]

# 演示内容的状态分布：已发布占多数（app 首页与标签页 / 频道页要有多条可见内容），
# 其余少量覆盖待审 / 草稿 / 驳回 / 下架 / 排期，方便在后台演示审核流程与状态流转
note_status_cycle = %w[
  published published published published published
  pending draft rejected archived scheduled
].freeze

if demo_content?
  note_seeds.each_with_index do |seed, index|
    note = Note.find_or_initialize_by(title: seed[:title])
    status = note_status_cycle[index % note_status_cycle.length]
    note.assign_attributes(
      cover_url: "#{note_image_api}?prompt=#{ERB::Util.url_encode(seed[:prompt])}&image_size=#{seed[:size]}",
      cover_ratio: note_cover_ratios.fetch(seed[:size]),
      author_name: seed[:author],
      avatar_color: note_avatar_colors[index % note_avatar_colors.length],
      likes_count: seed[:likes],
      channel: seed[:channel],
      sort: index + 1,
      status: status,
      # 排期态必须有未来的发布时间，否则模型校验不通过
      scheduled_at: status == "scheduled" ? 1.day.from_now : nil
    )
    note.save!
  end
else
  puts "跳过演示内容：生产环境如需样例数据请设置 SEED_DEMO_CONTENT=true"
end

# 频道图标与排序：频道由内容自动创建，这里补齐常用的展示配置
channel_seeds = [
  { name: "穿搭", icon: "👗", sort: 1 },
  { name: "美食", icon: "🍜", sort: 2 },
  { name: "彩妆", icon: "💄", sort: 3 },
  { name: "旅行", icon: "🏕️", sort: 4 },
  { name: "家居", icon: "🛋️", sort: 5 },
  { name: "萌宠", icon: "🐱", sort: 6 },
  { name: "好物", icon: "🛍️", sort: 7 },
  { name: "健身", icon: "🏃", sort: 8 },
  { name: "读书", icon: "📚", sort: 9 }
]
channel_seeds.each do |seed|
  Channel.find_or_initialize_by(name: seed[:name]).update!(
    icon: seed[:icon],
    sort: seed[:sort],
    status: :enabled
  )
end

puts "内容初始化完成：#{Note.count} 条内容（已发布 #{Note.published.count} 条）/ #{Channel.count} 个频道"
