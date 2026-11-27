<template>
  <div class="navbar-left">
    <el-button
      class="nav-toggle"
      text
      :icon="navIcon"
      :title="navTitle"
      @click="emit('toggle-sidebar')"
    />
    <el-breadcrumb separator="/">
      <el-breadcrumb-item v-for="(item, index) in breadcrumbs" :key="index">
        {{ item }}
      </el-breadcrumb-item>
    </el-breadcrumb>
  </div>

  <div class="navbar-right">
    <GlobalSearch />

    <el-popover placement="bottom-end" :width="264" trigger="click" popper-class="todo-popover">
      <template #reference>
        <el-badge :value="todoTotal" :max="99" :hidden="todoTotal === 0">
          <el-button text circle :icon="Bell" title="待办提醒" />
        </el-badge>
      </template>

      <div class="todo-panel">
        <p class="todo-panel__title">待办提醒</p>
        <template v-if="hasTodoPermission">
          <div v-if="userStore.hasPermission('content:review:list')" class="todo-item" @click="goTodo('/content/review')">
            <span>待审核内容</span>
            <b class="todo-item__count" :class="{ 'is-zero': !todoStore.counts.review }">
              {{ todoStore.counts.review }}
            </b>
          </div>
          <div v-if="userStore.hasPermission('content:report:list')" class="todo-item" @click="goTodo('/content/report')">
            <span>待处理举报</span>
            <b class="todo-item__count" :class="{ 'is-zero': !todoStore.counts.report }">
              {{ todoStore.counts.report }}
            </b>
          </div>
          <div v-if="userStore.hasPermission('system:login_log:list')" class="todo-item" @click="goTodo('/system/login-log')">
            <span>异常登录</span>
            <b class="todo-item__count" :class="{ 'is-zero': !todoStore.counts.abnormalLogin }">
              {{ todoStore.counts.abnormalLogin }}
            </b>
          </div>
          <p class="todo-panel__tip">每 60 秒自动刷新</p>
        </template>
        <p v-else class="todo-panel__empty">当前账号没有待办权限</p>
      </div>
    </el-popover>

    <el-tag v-if="userStore.isSuperAdmin && !isMobile" type="danger" size="small" effect="plain">超级管理员</el-tag>
    <el-dropdown @command="handleCommand">
      <span class="navbar-user">
        <!-- 有头像显示头像，没有则维持原来的通用图标 -->
        <el-avatar v-if="userStore.userInfo?.avatar_url" :src="userStore.userInfo.avatar_url" :size="24" />
        <el-icon v-else><UserFilled /></el-icon>
        <span v-if="!isMobile">{{ userStore.displayName }}</span>
        <el-icon><ArrowDown /></el-icon>
      </span>
      <template #dropdown>
        <el-dropdown-menu>
          <el-dropdown-item command="profile">个人中心</el-dropdown-item>
          <el-dropdown-item command="logout" divided>退出登录</el-dropdown-item>
        </el-dropdown-menu>
      </template>
    </el-dropdown>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowDown, Bell, Expand, Fold, Menu, UserFilled } from '@element-plus/icons-vue'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'
import { usePermissionStore } from '@/stores/permission'
import { useTodoStore } from '@/stores/todo'
import { useUserStore } from '@/stores/user'
import GlobalSearch from './GlobalSearch.vue'

const emit = defineEmits<{ 'toggle-sidebar': [] }>()

const props = defineProps<{ collapsed?: boolean; isMobile?: boolean }>()
const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const permissionStore = usePermissionStore()
const todoStore = useTodoStore()

// 移动端用汉堡图标，桌面端沿用折叠 / 展开图标
const navIcon = computed(() => {
  if (props.isMobile) return Menu
  return props.collapsed ? Expand : Fold
})

const navTitle = computed(() => {
  if (props.isMobile) return '打开菜单'
  return props.collapsed ? '展开侧栏' : '折叠侧栏'
})

const breadcrumbs = computed(() => {
  const titles = route.matched
    .map((item) => item.meta?.title as string | undefined)
    .filter((title): title is string => Boolean(title))
  // 移动端位置有限，只留当前页标题
  return props.isMobile ? titles.slice(-1) : titles
})

const todoTotal = computed(
  () => todoStore.counts.review + todoStore.counts.report + todoStore.counts.abnormalLogin
)

const hasTodoPermission = computed(
  () =>
    userStore.hasPermission('content:review:list') ||
    userStore.hasPermission('content:report:list') ||
    userStore.hasPermission('system:login_log:list')
)

function goTodo(path: string) {
  router.push(path)
}

async function handleCommand(command: string) {
  if (command === 'profile') {
    router.push('/profile')
    return
  }

  if (command === 'logout') {
    try {
      await ElMessageBox.confirm('确定要退出登录吗？', '提示', { type: 'warning' })
    } catch {
      return
    }
    await userStore.logout()
    permissionStore.reset()
    // 退出后整页刷新，清空已注册的动态路由，避免下一个账号看到上一个账号的菜单
    window.location.href = '/login'
  }
}
</script>

<style scoped>
.navbar-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex: 1;
}

.nav-toggle {
  color: var(--c-ink-2);
}

.navbar-right {
  display: flex;
  align-items: center;
  gap: 12px;
}

.navbar-user {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  cursor: pointer;
  color: #303133;
  outline: none;
}

/* 移动端收紧左右间距，避免图标挤到换行 */
@media (max-width: 768px) {
  .navbar-left {
    gap: 4px;
    min-width: 0;
  }

  .navbar-left :deep(.el-breadcrumb) {
    min-width: 0;
    overflow: hidden;
    white-space: nowrap;
  }

  .navbar-left :deep(.el-breadcrumb__item:last-child .el-breadcrumb__inner) {
    color: var(--c-ink-1) !important;
    font-weight: 500;
  }

  .navbar-right {
    gap: 6px;
    flex-shrink: 0;
  }
}
</style>

<style>
/* 待办弹层挂在 body 上，需用非 scoped 样式 */
.todo-popover {
  padding: 0 !important;
}

.todo-panel {
  padding: 10px;
}

.todo-panel__title {
  margin: 0 0 6px;
  padding: 0 6px;
  color: var(--c-ink-3);
  font-size: 12px;
}

.todo-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 8px 10px;
  border-radius: 8px;
  color: var(--c-ink-1);
  font-size: 13px;
  cursor: pointer;
  transition: background-color 0.2s ease;
}

.todo-item:hover {
  background: var(--c-accent-soft);
}

.todo-item__count {
  color: var(--c-accent);
  font-size: 13px;
}

.todo-item__count.is-zero {
  color: var(--c-ink-3);
  font-weight: 400;
}

.todo-panel__tip {
  margin: 6px 0 0;
  padding: 0 6px;
  color: var(--c-ink-3);
  font-size: 11px;
}

.todo-panel__empty {
  margin: 8px 0;
  color: var(--c-ink-3);
  font-size: 12px;
  text-align: center;
}
</style>
