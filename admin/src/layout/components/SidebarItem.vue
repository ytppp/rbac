<template>
  <el-sub-menu v-if="menu.children && menu.children.length" :index="menu.path">
    <template #title>
      <el-icon v-if="menu.icon">
        <component :is="menu.icon" />
      </el-icon>
      <span>{{ menu.name }}</span>
      <span v-if="badge" class="menu-badge">{{ badgeText }}</span>
    </template>

    <SidebarItem v-for="child in menu.children" :key="child.id" :menu="child" />
  </el-sub-menu>

  <el-menu-item v-else :index="menu.path">
    <el-icon v-if="menu.icon">
      <component :is="menu.icon" />
    </el-icon>
    <template #title>
      <span>{{ menu.name }}</span>
      <span v-if="badge" class="menu-badge">{{ badgeText }}</span>
    </template>
  </el-menu-item>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import { useTodoStore } from '@/stores/todo'
import type { MenuItem } from '@/types'

const props = defineProps<{ menu: MenuItem }>()

const todoStore = useTodoStore()
const badge = computed(() => todoStore.badgeFor(props.menu.path))
const badgeText = computed(() => (badge.value > 99 ? '99+' : String(badge.value)))
</script>

<style scoped>
/* 待办数量：贴在菜单文字右侧的小胶囊 */
.menu-badge {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 18px;
  height: 18px;
  margin-left: 6px;
  padding: 0 5px;
  border-radius: 9px;
  background: var(--c-accent);
  color: #fff;
  font-size: 11px;
  font-weight: 600;
  line-height: 1;
}
</style>
