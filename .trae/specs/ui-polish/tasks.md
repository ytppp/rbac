# 界面优化 Tasks

- [x] T1 新增 `admin/src/utils/query.ts`（queryString / queryNumber / queryBoolean / toRouteQuery / matchesRouteQuery）
- [x] T2 新增 `admin/src/components/PageEmpty.vue`（title/description/retry/action + actions 插槽）
- [x] T3 新增 `admin/src/components/FormDrawer.vue`（sm/md/lg、extra/footer 插槽、dirty 关闭确认、固定底栏）
- [x] T4 新增 `admin/src/stores/todo.ts`（三类待办计数、权限过滤、60s 轮询）
- [x] T5 新增 `admin/src/layout/components/GlobalSearch.vue`（Ctrl/Cmd+K、防抖 300ms、内容+用户跳转）
- [x] T6 改造 `layout/index.vue`：侧栏折叠 + localStorage + todoStore 生命周期
- [x] T7 改造 `SidebarMenu.vue` / `SidebarItem.vue`：折叠模式 + 待办徽标
- [x] T8 改造 `Navbar.vue`：折叠按钮 + 全局搜索入口 + 待办弹层
- [x] T9 改造 `content/note/index.vue`：URL 同步、跨页选择、操作列更多、PageEmpty、窄屏列收敛（不动编辑器主体）
- [x] T10 改造 `content/review/index.vue`：URL 同步、跨页选择、操作列更多、PageEmpty、窄屏列收敛
- [x] T11 改造 `content/media/index.vue`：URL 同步、跨页选择、PageEmpty
- [x] T12 改造 `system/user/index.vue`：URL 同步、操作列更多、PageEmpty、4 个表单迁 FormDrawer、窄屏列收敛
- [x] T13 改造 `system/message/index.vue`：发送消息迁 FormDrawer
- [x] T14 `docker compose exec -T admin npm run build` 通过
- [x] T15 浏览器抽查：URL 还原、跨页勾选、更多菜单、折叠、Ctrl+K、抽屉未保存确认
