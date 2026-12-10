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

# 详情页正文素材：开篇 + 分段正文 + 标签；旅行类再补一段带坐标的行程。
# 没有这些字段时，详情页会显示「暂无正文内容」。
note_details = {
  "夏日清爽穿搭｜白衬衫 + 直筒牛仔，通勤也能很松弛" => {
    intro: "这套是我今年夏天穿得最多的一套：白衬衫、直筒牛仔、平底鞋，三件就够。",
    detail: "衬衫选亚麻混纺，垂坠感好又透气，袖口随便挽两折就有松弛感；牛仔裤挑中腰直筒，遮胯又不挑腿型。",
    tags: %w[通勤穿搭 夏日穿搭]
  },
  "一人食的仪式感：番茄意面配牛油果沙拉" => {
    intro: "一个人吃饭也值得摆盘。番茄意面配牛油果沙拉，20 分钟就能上桌。",
    detail: "意面煮到八分熟留一点硬芯，番茄先炒出沙再加水收汁；沙拉只用橄榄油、柠檬汁和一点黑胡椒，酸度刚好解腻。",
    tags: %w[一人食 意面]
  },
  "通勤妆 10 分钟搞定｜三步出门不慌张" => {
    intro: "早上时间紧，我把通勤妆压缩成三步：底妆、眉毛、唇色。",
    detail: "底妆用带防晒的轻薄款，遮瑕只点黑眼圈和痘印；眉毛顺着毛流补空隙就好，最后选一支略深的豆沙色，气色立刻起来。",
    tags: %w[通勤妆 化妆教程]
  },
  "周末去露营｜天幕一搭，夏天就慢下来了" => {
    intro: "周六一早出发，两个半小时到营地，天幕一搭，整个下午就慢下来了。",
    detail: "营地选在背风的草甸，白天遮阳、夜里挡露水；桌椅都放在天幕下，烧水泡茶刚好。",
    tags: %w[露营 周末去哪儿],
    trip: {
      type: "driving",
      origin: { "lng" => 104.0665, "lat" => 30.5723, "name" => "成都" },
      destination: { "lng" => 101.9570, "lat" => 30.0500, "name" => "康定" },
      duration: 9000,
      note: "成都出发走雅康高速，两个半小时到康定，营地在下高速后 20 分钟车程。"
    }
  },
  "出租屋改造｜2000 块把客厅换了个气质" => {
    intro: "房子是租的，但客厅可以不将就。2000 块，我换了沙发套、书架和灯。",
    detail: "先定动线再买家具：沙发靠墙、书架贴侧墙，中间留出 80cm 过道；主灯换成暖光落地灯，晚上立刻柔和下来。",
    tags: %w[租房改造 家居布置]
  },
  "健身打卡 Day 30｜坚持一个月真实变化" => {
    intro: "30 天，每周三次，每次 40 分钟，我记录了体重、围度和睡眠。",
    detail: "前两周只做基础动作：深蹲、硬拉、划船，重量轻但动作标准；第三周开始加组数，睡眠变沉是最明显的变化。",
    tags: %w[健身打卡 新手健身]
  },
  "秋日复古穿搭｜卡其风衣配马丁靴真的显高" => {
    intro: "卡其风衣配马丁靴是我秋天最稳的组合，显高又不挑场合。",
    detail: "风衣选过膝一点的版型，腰带系松更自然；靴子挑厚底款，裤脚刚好盖住鞋帮，比例就出来了。",
    tags: %w[秋冬穿搭 复古风]
  },
  "自制生椰拿铁｜比外面买的还香" => {
    intro: "试了五次，终于把生椰拿铁的比例调到满意。",
    detail: "浓缩咖啡 30ml、椰乳 150ml、冰块一杯，先倒椰乳再缓慢注入咖啡，分层好看也不甜腻。",
    tags: %w[咖啡 自制饮品]
  },
  "打工人的 5 分钟早餐｜三明治 + 热美式" => {
    intro: "早上多睡 10 分钟的秘密：前一晚备好料，早上 5 分钟组装。",
    detail: "吐司烤脆，夹煎蛋和生菜，撒一点黑胡椒；美式用挂耳冲，水烧到 92 度左右口感最好。",
    tags: %w[早餐 快手菜]
  },
  "海边小城散步｜慢下来的三天" => {
    intro: "三天两城，从青岛一路向东到威海，全程都在海边走。",
    detail: "早上沿海边栈道散步，下午在老城区喝咖啡，晚上找家小馆吃点海鲜，节奏慢下来反而看得更多。",
    tags: %w[海边旅行 山东],
    trip: {
      type: "driving",
      origin: { "lng" => 120.3826, "lat" => 36.0671, "name" => "青岛" },
      destination: { "lng" => 122.1204, "lat" => 37.5131, "name" => "威海" },
      duration: 10800,
      note: "青岛到威海约 3 小时，全程高速，沿海一侧风景更好。"
    }
  },
  "护肤空瓶记｜这几瓶是真的会回购" => {
    intro: "整理了今年的空瓶，挑出四件真的会回购的。",
    detail: "洁面选氨基酸类，洗完不紧绷；精华按需求叠加，屏障不稳时只留保湿和修护两样。",
    tags: %w[护肤 空瓶记]
  },
  "治愈系书单｜适合睡前读的 5 本" => {
    intro: "睡前一小时不看手机，换成纸质书，入睡快了很多。",
    detail: "这五本都不厚，文字平静：散文、随笔、短篇各一两本，读几页就能放下，不会越看越清醒。",
    tags: %w[书单 睡前阅读]
  },
  "山间民宿｜推窗就是云海，值了" => {
    intro: "为了看一次云海，我在山里住了两晚。",
    detail: "民宿在半山腰，落地窗正对山谷；清晨六点云海从谷底漫上来，坐在床边就能看完整个过程。",
    tags: %w[民宿 云南旅行],
    trip: {
      type: "driving",
      origin: { "lng" => 100.2676, "lat" => 25.6065, "name" => "大理" },
      destination: { "lng" => 100.2330, "lat" => 26.8721, "name" => "丽江" },
      duration: 7200,
      note: "大理到丽江约 2 小时，山路弯多，建议白天开。"
    }
  },
  "猫咪的午后｜阳光是最好的滤镜" => {
    intro: "下午三点的阳光斜进客厅，猫准时躺到那块地毯上。",
    detail: "拍猫不用刻意摆拍，等它自己找好位置；顺光拍毛色干净，逆光拍轮廓更好看。",
    tags: %w[萌宠 猫咪日常]
  },
  "平价好物｜帆布包和墨镜，出门百搭" => {
    intro: "两件加起来不到 200 块，却是我出门频率最高的组合。",
    detail: "帆布包选有内衬和侧袋的，装得下水杯和伞；墨镜选窄框，脸小一圈还不压鼻梁。",
    tags: %w[好物推荐 平价好物]
  },
  "露营烧烤｜夜里那点炭火和灯光" => {
    intro: "夏天的露营，重头戏永远是晚上那顿烧烤。",
    detail: "炭火分成两区，一边猛火快烤、一边小火保温；肉提前腌好真空带去，现场只负责烤和吃。",
    tags: %w[露营烧烤 户外美食]
  },
  "北欧风客厅｜灰色沙发这样搭最舒服" => {
    intro: "灰色沙发不难搭，关键是压住冷感、加一点暖色。",
    detail: "地毯选几何纹增加层次，抱枕用米白和砖红各两个；再放一盏暖光落地灯，晚上气氛就出来了。",
    tags: %w[北欧风 客厅搭配]
  },
  "手冲咖啡教程｜注水这一步决定了风味" => {
    intro: "同一支豆子，注水方式不同，风味能差出一大截。",
    detail: "先闷蒸 30 秒让咖啡粉排气，之后分三段绕圈注水；水流细而稳，总时长控制在两分半左右。",
    tags: %w[手冲咖啡 咖啡教程]
  }
}.freeze

# 每个频道的通用建议，作为每篇内容的第二段
NOTE_CHANNEL_TIPS = {
  "穿搭" => "面料优先看垂坠感和透气度，颜色控制在三种以内更好搭。",
  "美食" => "食材按两人份准备，调味先少后多，尝过再补。",
  "彩妆" => "上妆前先做好保湿，底妆薄涂两层比厚涂一层更服帖。",
  "旅行" => "尽量避开节假日，工作日出发人少、住宿也便宜。",
  "家居" => "先定动线再买家具，尺寸量三遍，过道至少留 80cm。",
  "健身" => "从每周三次、每次 30 分钟开始，动作标准比重量重要。",
  "萌宠" => "换季注意毛球和饮水，家里常备一条吸水毛巾。",
  "好物" => "优先选耐用、易打理的基础款，颜色尽量百搭。",
  "读书" => "每天固定 20 分钟，比周末猛读三小时更容易坚持。"
}.freeze

# 组装 sections：现场记录（两张图）+ 实用信息 + 可选路线
def note_sections_for(image_api, seed, info, cover_url)
  sections = [
    {
      "title" => "现场记录",
      "content" => info[:detail],
      "images" => [ cover_url, note_detail_image(image_api, seed) ]
    },
    {
      "title" => "实用信息",
      "content" => NOTE_CHANNEL_TIPS.fetch(seed[:channel], "更多细节可以在评论里问我。")
    }
  ]

  trip = info[:trip]
  if trip
    sections << {
      "title" => "路线",
      "content" => trip[:note],
      "type" => trip[:type],
      "origin" => trip[:origin],
      "destination" => trip[:destination],
      "duration" => trip[:duration]
    }
  end

  sections
end

# 详情页段内配图：用同一条提示词换一张近景，避免和封面重复
def note_detail_image(image_api, seed)
  prompt = "#{seed[:prompt]}, close up detail shot"
  "#{image_api}?prompt=#{ERB::Util.url_encode(prompt)}&image_size=landscape_4_3"
end

# 演示内容的状态分布：已发布占多数（app 首页与标签页 / 频道页要有多条可见内容），
# 其余少量覆盖待审 / 草稿 / 驳回 / 下架 / 排期，方便在后台演示审核流程与状态流转
note_status_cycle = %w[
  published published published published published
  pending draft rejected archived scheduled
].freeze

if demo_content?
  note_seeds.each_with_index do |seed, index|
    note = Note.find_or_initialize_by(title: seed[:title])
    info = note_details.fetch(seed[:title])
    cover_url = "#{note_image_api}?prompt=#{ERB::Util.url_encode(seed[:prompt])}&image_size=#{seed[:size]}"
    status = note_status_cycle[index % note_status_cycle.length]

    note.assign_attributes(
      cover_url: cover_url,
      cover_ratio: note_cover_ratios.fetch(seed[:size]),
      author_name: seed[:author],
      avatar_color: note_avatar_colors[index % note_avatar_colors.length],
      likes_count: seed[:likes],
      channel: seed[:channel],
      sort: index + 1,
      # 开篇正文 + 分段正文：详情页不再显示「暂无正文内容」
      content: info[:intro],
      sections: note_sections_for(note_image_api, seed, info, cover_url),
      status: status,
      # 排期态必须有未来的发布时间，否则模型校验不通过
      scheduled_at: status == "scheduled" ? 1.day.from_now : nil
    )
    note.save!
    # 标签同步：标签页需要有内容可展示
    note.tags = info[:tags].map { |name| Tag.find_or_create_by!(name: name) }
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
