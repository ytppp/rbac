<template>
  <el-container class="app-layout">
    <!-- 移动端侧栏遮罩：点击关闭抽屉 -->
    <div v-if="isMobile && mobileOpen" class="app-mask" @click="mobileOpen = false" />

    <el-aside
      :width="isMobile ? '240px' : collapsed ? '64px' : '220px'"
      class="app-aside"
      :class="{ 'is-mobile': isMobile, 'is-open': mobileOpen }"
    >
      <div class="app-logo" :class="{ 'is-collapsed': !isMobile && collapsed }">
        <span class="logo-mark">
          <!-- 指南针：和 app 端 header 的品牌标记同款 -->
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
            <circle cx="12" cy="12" r="10"/>
            <polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76"/>
          </svg>
        </span>
        <span v-if="isMobile || !collapsed" class="logo-text">
          <span class="logo-name">{{ appTitle }}</span>
          <span class="logo-sub">Admin Console</span>
        </span>
      </div>
      <SidebarMenu :collapsed="isMobile ? false : collapsed" />
    </el-aside>

    <el-container>
      <el-header height="56px" class="app-header">
        <Navbar :collapsed="collapsed" :is-mobile="isMobile" @toggle-sidebar="toggleSidebar" />
      </el-header>
      <el-main class="app-main" :class="{ 'is-collapsed': collapsed }">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import Navbar from './components/Navbar.vue'
import SidebarMenu from './components/SidebarMenu.vue'
import { useTodoStore } from '@/stores/todo'
import { useMobile } from '@/utils/responsive'

const appTitle = import.meta.env.VITE_APP_TITLE || '行迹'
const SIDEBAR_KEY = 'admin:sidebar-collapsed'

const route = useRoute()
const todoStore = useTodoStore()
const { isMobile } = useMobile()
// 折叠状态记在本地，刷新后保持
const collapsed = ref(localStorage.getItem(SIDEBAR_KEY) === '1')
// 移动端侧栏抽屉的开合状态，不持久化，进页面默认收起
const mobileOpen = ref(false)

function toggleSidebar() {
  // 移动端没有折叠态，改为抽屉开合
  if (isMobile.value) {
    mobileOpen.value = !mobileOpen.value
    return
  }
  collapsed.value = !collapsed.value
  localStorage.setItem(SIDEBAR_KEY, collapsed.value ? '1' : '0')
}

onMounted(() => todoStore.start())
onBeforeUnmount(() => todoStore.stop())
// 处理完审核 / 举报后回到列表时顺手刷新徽标
watch(() => route.path, () => {
  mobileOpen.value = false
  todoStore.refresh()
})
// 从移动端切回桌面端时，收起抽屉，避免留下遮罩
watch(isMobile, (val) => {
  if (!val) mobileOpen.value = false
})
</script>

<style scoped>
.app-layout {
  height: 100vh;
}

/* ===== 侧边栏：深海岸青 ===== */
.app-aside {
  background: var(--c-side-bg);
  overflow-y: auto;
  overflow-x: hidden;
  border-right: none;
  box-shadow: 2px 0 12px rgba(14, 124, 134, 0.15);
  transition: width 0.2s ease;
}

/* 细滚动条适配深色侧边栏 */
.app-aside::-webkit-scrollbar-thumb {
  background: rgba(255, 255, 255, 0.12);
}
.app-aside::-webkit-scrollbar-thumb:hover {
  background: rgba(255, 255, 255, 0.22);
}

/* Logo 区：渐变方块 + 文字 */
.app-logo {
  display: flex;
  align-items: center;
  gap: 10px;
  height: 56px;
  padding: 0 18px;
  background: var(--c-side-logo);
  border-bottom: 1px solid rgba(255, 255, 255, 0.06);
}

/* 折叠后只留图标，水平居中 */
.app-logo.is-collapsed {
  justify-content: center;
  padding: 0;
}

.logo-mark {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 30px;
  height: 30px;
  border-radius: 9px;
  background: var(--c-brand-gradient);
  color: #fff;
  box-shadow: 0 4px 10px rgba(14, 124, 134, 0.35);
  flex-shrink: 0;
}

.logo-text {
  display: flex;
  flex-direction: column;
  line-height: 1.15;
  overflow: hidden;
}

.logo-name {
  color: #fff;
  font-size: 15px;
  font-weight: 600;
  letter-spacing: 1px;
  white-space: nowrap;
}

.logo-sub {
  color: rgba(168, 192, 196, 0.6);
  font-size: 9px;
  letter-spacing: 0.24em;
  text-transform: uppercase;
  white-space: nowrap;
}

/* ===== 顶部栏：暖白 + 毛玻璃 ===== */
.app-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  background: var(--c-header-bg);
  backdrop-filter: saturate(180%) blur(14px);
  -webkit-backdrop-filter: saturate(180%) blur(14px);
  border-bottom: 1px solid var(--c-line);
  padding: 0 20px;
  height: 56px;
}

/* ===== 主内容区：暖沙底 ===== */
.app-main {
  background-color: var(--c-page);
  padding: 0;
  overflow-y: auto;
}

/* 侧栏折叠后把页面放宽：全局 1600px 上限在宽屏下会留下多余空白 */
.app-main.is-collapsed :deep(.page-container) {
  max-width: 1920px;
}

/* ===== 移动端：侧栏改为滑出抽屉 ===== */
.app-aside.is-mobile {
  position: fixed;
  top: 0;
  bottom: 0;
  left: 0;
  z-index: 2001;
  width: 240px !important;
  transform: translateX(-100%);
  transition: transform 0.24s ease;
  box-shadow: 4px 0 24px rgba(21, 47, 49, 0.28);
}

.app-aside.is-mobile.is-open {
  transform: translateX(0);
}

.app-mask {
  position: fixed;
  inset: 0;
  z-index: 2000;
  background: rgba(21, 47, 49, 0.42);
}

/* 移动端顶部栏收紧内边距 */
@media (max-width: 768px) {
  .app-header {
    padding: 0 10px;
  }
}

</style>
