<template>
  <div class="page-empty">
    <div class="page-empty__icon">
      <el-icon :size="26"><component :is="icon || Document" /></el-icon>
    </div>
    <p class="page-empty__title">{{ title }}</p>
    <p v-if="description" class="page-empty__desc">{{ description }}</p>
    <div v-if="hasActions" class="page-empty__actions">
      <slot name="actions">
        <el-button v-if="retryText" :icon="Refresh" @click="emit('retry')">{{ retryText }}</el-button>
        <el-button v-if="actionText" :type="actionType" @click="emit('action')">{{ actionText }}</el-button>
      </slot>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, useSlots } from 'vue'
import { Document, Refresh } from '@element-plus/icons-vue'
import type { Component } from 'vue'

const props = withDefaults(
  defineProps<{
    title: string
    description?: string
    /** 空态图标，默认文档图标 */
    icon?: Component
    retryText?: string
    actionText?: string
    actionType?: 'primary' | 'success' | 'warning' | 'danger'
  }>(),
  {
    description: '',
    retryText: '',
    actionText: '',
    actionType: 'primary'
  }
)

const emit = defineEmits<{ retry: []; action: [] }>()

const slots = useSlots()
const hasActions = computed(() => Boolean(props.retryText || props.actionText || slots.actions))
</script>

<style scoped>
.page-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 44px 20px;
  text-align: center;
}

.page-empty__icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 56px;
  height: 56px;
  margin-bottom: 14px;
  border-radius: 50%;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary-light-3);
}

.page-empty__title {
  margin: 0;
  color: var(--c-ink-1);
  font-size: 14px;
  font-weight: 600;
}

.page-empty__desc {
  max-width: 420px;
  margin: 6px 0 0;
  color: var(--c-ink-3);
  font-size: 12px;
  line-height: 1.7;
}

.page-empty__actions {
  display: flex;
  gap: 10px;
  margin-top: 16px;
}
</style>
