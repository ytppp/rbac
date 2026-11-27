# 后台界面优化 Spec

## 目标
在不改后端接口、不新增 npm 依赖、保留 `v-perm` 权限判断与现有状态机行为的前提下，完成 4 项界面优化：

1. 列表页体验：筛选条件同步到 URL（刷新/分享可还原）、空态/错态统一、窄屏收敛次要列。
2. 操作列收敛 + 跨页选择：主操作外露，次要操作收进「更多」；表格勾选跨页保留。
3. 统一表单抽屉 FormDrawer：用户编辑/封禁、消息发送等表单迁入抽屉，底部固定操作条 + 未保存保护。
4. 导航与提醒：侧栏折叠、Navbar 全局搜索（Ctrl/Cmd+K）、待办徽标与入口。

## 约束
- 只改 `admin/` 前端；不新增依赖，不建后端接口。
- 注释用中文；不改内容发布页已完成的编辑器主体（只改列表区）。
- 不新建 md 之外的非必要文件；构建用 `docker compose exec -T admin npm run build`。

## 新增文件

### `admin/src/utils/query.ts`
- `queryString(source: LocationQuery, key: string): string | undefined`：读 URL 字符串参数，空串返回 undefined。
- `queryNumber(source, key): number | undefined`：非数字返回 undefined。
- `queryBoolean(source, key): boolean | undefined`：`1/true` 为 true。
- `toRouteQuery(values, defaults?)`：过滤 `undefined/null/''` 与等于默认值的项，返回 `Record<string,string>`，保持地址简洁。
- `matchesRouteQuery(source, values)`：比较当前 URL 与目标 query 是否一致，供 watch 防循环。

### `admin/src/components/PageEmpty.vue`
- props：`title`、`description?`、`retryText?`、`actionText?`、`actionType?`。
- emits：`retry`、`action`。
- 具名插槽 `actions`（父级可放带 `v-perm` 的按钮，覆盖默认按钮）。
- 统一空态视觉：圆形图标底 + 标题 + 说明 + 操作区。

### `admin/src/components/FormDrawer.vue`
- 基于 `el-drawer`，`append-to-body`、`destroy-on-close=false`、`close-on-click-modal=false`。
- props：`modelValue`、`title`、`size`（`sm=420 / md=560 / lg=760`，默认 md）、`submitText`（默认「保存」）、`submitType`（默认 primary）、`loading`、`dirty`。
- emits：`update:modelValue`、`submit`、`closed`。
- 插槽：`extra`（标题右侧）、默认（表单体）、`footer`（默认「取消 / 保存」）。
- `before-close`：`dirty` 为真时 `ElMessageBox.confirm('表单还有未保存的修改，确定关闭吗？')`。
- 非 scoped 样式命名空间 `.form-drawer`：底部固定操作条、统一内边距。

### `admin/src/stores/todo.ts`
- Pinia store，`counts = reactive({ review, report, abnormalLogin })`。
- `refresh()`：按权限分别请求
  - `fetchReviewQueue({ scope:'pending', per_page:1 })` → `summary.pending`
  - `fetchReports({ status:'pending', per_page:1 })` → `meta.total`
  - `fetchLoginLogs({ abnormal:true, per_page:1 })` → `summary.abnormal`
  - 每个请求独立 try/catch，失败置 0，不影响其它徽标。
- `badgeFor(path)`：`/content/review`→review、`/content/report`→report、`/system/login-log`→abnormalLogin。
- `start()/stop()`：挂载时立即刷新 + 60s 轮询；`stop` 清理定时器。

### `admin/src/layout/components/GlobalSearch.vue`
- 触发按钮（放大镜 + 「搜索」+ `Ctrl K` 提示），Navbar 内使用。
- 弹层含搜索框；`Ctrl/Cmd+K` 打开，`Esc` 关闭。
- 300ms 防抖，分别按权限搜索：
  - 内容：`fetchNotes({ keyword, per_page:5 })` → 跳 `/content/note?keyword=...`
  - 用户：`fetchUsers({ keyword, per_page:5 })` → 跳 `/system/user?keyword=...`
- 结果为空显示「没有匹配结果」，加载态与错误态不打断输入。

## 修改文件

### `admin/src/layout/index.vue`
- 新增 `collapsed` 状态，初值读 `localStorage['admin:sidebar-collapsed']`，切换时写回；`el-aside` 宽度 220px / 64px。
- `collapsed` 时隐藏 logo 文案；把 `collapsed` 传给 `SidebarMenu`，把 `collapsed` + `toggle` 传给 `Navbar`。
- `onMounted` 启动 `todoStore.start()`，`onBeforeUnmount` 调用 `stop()`；`watch(route.path)` 触发 `refresh()`。

### `admin/src/layout/components/SidebarMenu.vue`
- props `collapsed`；`el-menu` 增加 `:collapse="collapsed"`、`:collapse-transition="false"`。
- 折叠时收紧内边距，子菜单浮层保持深色背景。

### `admin/src/layout/components/SidebarItem.vue`
- 引入 `todoStore`，`badgeFor(menu.path)` 有值时在菜单标题旁渲染 `el-badge`（`max=99`）。
- 折叠态不渲染徽标。

### `admin/src/layout/components/Navbar.vue`
- 左侧新增折叠按钮（`Fold/Expand` 图标，`title` 提示）。
- 中部/右侧加入 `GlobalSearch`。
- 新增「待办」`el-popover`：三行分别展示待审核、待处理举报、异常登录及数量，点击跳对应页面；数量为 0 时仍可进入列表。
- 保留现有面包屑、超管标签、用户下拉与退出逻辑。

### `admin/src/views/content/note/index.vue`（仅列表区）
- `el-table` 增加 `row-key="id"`，selection 列增加 `:reserve-selection="true"`；`loadList()` 中删除 `clearSelection()`；批量操作成功后显式 `clearSelection()`。
- 操作列 340px → 约 200px：外露「查看 / 编辑」，其余（提交审核、撤回、审核历史、删除）收入「更多」下拉；保留全部 `v-perm` 与 `canXxx` 判断。
- 表格 `#empty` 插槽接 `PageEmpty`，按是否有筛选条件切换文案，提供「重新加载」与「新增内容」。
- URL 同步：`keyword/channel/status/page/per_page`；`loadList()` 开头 `router.replace` 同步；`onMounted` 先还原再加载；`watch(route.query)` 仅在与当前筛选不一致时还原并重载（防循环）。

### `admin/src/views/content/review/index.vue`
- 表格 `row-key="id"` + selection `:reserve-selection="true"`；`refresh()` 仍显式清空勾选。
- 操作列 260px → 约 200px：「查看 / 通过 / 驳回」外露，「审核历史」收进「更多」。
- `#empty` 接 `PageEmpty`，文案区分「待审核为空」与「筛选无结果」。
- URL 同步：`scope/keyword/channel/status/overdue/page/per_page`；切换 tab 时写回 URL。

### `admin/src/views/content/media/index.vue`
- `el-empty` 换成 `PageEmpty`，提供「重新加载 / 上传图片」。
- 跨页保留选择：`loadList()` 不再按当前页裁剪 `selectedIds`；筛选变化也不再清空；批量删除成功后清空。
- URL 同步：`keyword/usage/page/per_page`。

### `admin/src/views/system/user/index.vue`
- 操作列 460px → 约 200px：外露「详情 / 编辑」，其余（封禁或解封、禁言或解除禁言、重置密码、删除）收入「更多」下拉；禁用条件与 `PROTECTED_TIP` 提示保留。
- 表格 `#empty` 接 `PageEmpty`，提供「重新加载 / 新增用户」。
- URL 同步：`keyword/status/role_id/page/per_page`。
- 新增/编辑、重置密码、封禁、禁言 4 个 `el-dialog` 迁移到 `FormDrawer`，字段、校验、提交逻辑不变；新增/编辑与封禁/禁言启用 `dirty` 未保存保护，`@closed` 继续走原有重置函数。

### `admin/src/views/system/message/index.vue`
- 发送消息 `el-dialog` 迁移到 `FormDrawer`（md），底部「取消 / 发送」，`dirty` 基于 `target/title/body/user_id`。

## 验证
1. `docker compose exec -T admin npm run build` 通过（vue-tsc 严格检查、noUnusedLocals）。
2. 浏览器抽查（admin 5173，admin@example.com / Admin@123456）：
   - 内容页筛选后地址栏带参数，刷新还原；分页跨页勾选后批量条数量保持。
   - 审核页「更多」中的审核历史可用；审核后徽标数量刷新。
   - 用户页操作列无横向溢出，「更多」内封禁/禁言/重置密码/删除与原行为一致。
   - 侧栏折叠后刷新仍保持；Ctrl+K 可搜索内容与用户并跳转。
   - 图片素材页跨页勾选后批量删除提示数量正确。
   - 表单抽屉未保存关闭时出现二次确认。

## 风险与回滚
- URL 同步的 watch 可能造成来回触发：用 `matchesRouteQuery` 判断，仅外部变化时还原。
- 跨页选择可能包含已删除行：批量接口本身会跳过错行，前端在批量成功后清空。
- 抽屉/下拉迁移均为纯 UI 包装，若异常可按文件粒度回滚，不影响后端。
