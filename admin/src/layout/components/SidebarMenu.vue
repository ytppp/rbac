<template>
  <el-menu
    :default-active="activeMenu"
    router
    unique-opened
    :collapse="collapsed"
    :collapse-transition="false"
    background-color="transparent"
    text-color="var(--c-side-text)"
    active-text-color="var(--c-side-text-active)"
    class="sidebar-menu"
    :class="{ 'is-collapsed': collapsed }"
  >
    <SidebarItem v-for="menu in permissionStore.menus" :key="menu.id" :menu="menu" />
  </el-menu>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import { usePermissionStore } from '@/stores/permission'
import SidebarItem from './SidebarItem.vue'

defineProps<{ collapsed?: boolean }>()

const route = useRoute()
const permissionStore = usePermissionStore()

const activeMenu = computed(() => route.path)
</script>

<style scoped>
.sidebar-menu {
  border-right: none;
  padding: 8px 10px 16px;
}

/* 折叠态：收紧内边距，图标居中；徽标在折叠时隐藏 */
.sidebar-menu.is-collapsed {
  padding: 8px 6px 16px;
}

.sidebar-menu.is-collapsed :deep(.el-menu-item),
.sidebar-menu.is-collapsed :deep(.el-sub-menu__title) {
  padding-left: 0 !important;
  padding-right: 0 !important;
  justify-content: center;
}

.sidebar-menu.is-collapsed :deep(.el-menu-item .el-icon),
.sidebar-menu.is-collapsed :deep(.el-sub-menu__title .el-icon) {
  margin-right: 0 !important;
}

/* 折叠时一级菜单的图标包在绝对定位的 tooltip 触发层里，需要单独居中 */
.sidebar-menu.is-collapsed :deep(.el-menu-item .el-menu-tooltip__trigger) {
  justify-content: center;
  padding: 0 !important;
}

/* 折叠时隐藏子菜单右侧箭头：它会把图标挤偏，导致和一级菜单不在一条竖线上 */
.sidebar-menu.is-collapsed :deep(.el-sub-menu__icon-arrow) {
  display: none;
}

.sidebar-menu.is-collapsed :deep(.menu-badge) {
  display: none;
}

/* 菜单项：圆角 + 微妙 hover */
.sidebar-menu :deep(.el-menu-item) {
  border-radius: 10px;
  margin: 2px 0;
  height: 40px;
  line-height: 40px;
  padding-left: 14px !important;
  transition: background-color 0.2s ease, color 0.2s ease;
}

.sidebar-menu :deep(.el-menu-item:hover) {
  background-color: rgba(255, 255, 255, 0.08) !important;
  color: #fff !important;
}

/* 激活态：品牌渐变背景 */
.sidebar-menu :deep(.el-menu-item.is-active) {
  background: var(--c-brand-gradient) !important;
  color: #fff !important;
  font-weight: 600;
  box-shadow: 0 4px 12px rgba(14, 124, 134, 0.3);
}

/* 子菜单标题 */
.sidebar-menu :deep(.el-sub-menu__title) {
  border-radius: 10px;
  margin: 2px 0;
  height: 40px;
  line-height: 40px;
  padding-left: 14px !important;
}

.sidebar-menu :deep(.el-sub-menu__title:hover) {
  background-color: rgba(255, 255, 255, 0.08) !important;
  color: #fff !important;
}

/* 子菜单弹出层 */
.sidebar-menu :deep(.el-menu--inline) {
  background: rgba(0, 0, 0, 0.2) !important;
  border-radius: 10px;
  padding: 4px 6px !important;
  margin: 2px 0;
}

.sidebar-menu :deep(.el-menu--inline .el-menu-item) {
  padding-left: 28px !important;
  font-size: 13px;
  height: 36px;
  line-height: 36px;
}
</style>
