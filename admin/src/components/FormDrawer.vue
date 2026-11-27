<template>
  <el-drawer
    :model-value="modelValue"
    class="form-drawer"
    :size="SIZE_MAP[size]"
    :show-close="false"
    :close-on-click-modal="false"
    append-to-body
    :before-close="handleBeforeClose"
    @update:model-value="emit('update:modelValue', $event)"
    @closed="emit('closed')"
  >
    <template #header>
      <div class="form-drawer__head">
        <span class="form-drawer__title">{{ title }}</span>
        <div class="form-drawer__extra">
          <slot name="extra" />
          <el-button text :icon="Close" @click="requestClose">关闭</el-button>
        </div>
      </div>
    </template>

    <div class="form-drawer__body">
      <slot />
    </div>

    <template #footer>
      <div class="form-drawer__footer">
        <slot name="footer">
          <el-button @click="requestClose">取消</el-button>
          <el-button :type="submitType" :loading="loading" @click="emit('submit')">
            {{ submitText }}
          </el-button>
        </slot>
      </div>
    </template>
  </el-drawer>
</template>

<script setup lang="ts">
import { Close } from '@element-plus/icons-vue'
import { ElMessageBox } from 'element-plus/es/components/message-box/index'

const props = withDefaults(
  defineProps<{
    modelValue: boolean
    title: string
    /** 抽屉宽度：sm 420 / md 560 / lg 760 */
    size?: 'sm' | 'md' | 'lg'
    submitText?: string
    submitType?: 'primary' | 'success' | 'warning' | 'danger'
    loading?: boolean
    /** 有未保存修改时，关闭前二次确认 */
    dirty?: boolean
  }>(),
  {
    size: 'md',
    submitText: '保存',
    submitType: 'primary',
    loading: false,
    dirty: false
  }
)

const emit = defineEmits<{
  'update:modelValue': [value: boolean]
  submit: []
  closed: []
}>()

const SIZE_MAP: Record<'sm' | 'md' | 'lg', string> = {
  sm: '420px',
  md: '560px',
  lg: '760px'
}

/** 有未保存内容时返回 false，让调用方留在抽屉里 */
async function confirmClose() {
  if (!props.dirty) return true

  try {
    await ElMessageBox.confirm('表单还有未保存的修改，确定关闭吗？', '未保存提醒', {
      type: 'warning',
      confirmButtonText: '放弃修改',
      cancelButtonText: '继续编辑'
    })
    return true
  } catch {
    return false
  }
}

/** el-drawer 自身的关闭动作（遮罩、Esc）走这里 */
function handleBeforeClose(done: () => void) {
  confirmClose().then((confirmed) => {
    if (confirmed) done()
  })
}

/** 自定义关闭按钮与取消按钮同样受未保存保护 */
async function requestClose() {
  const confirmed = await confirmClose()
  if (confirmed) emit('update:modelValue', false)
}
</script>

<!-- 抽屉挂在 body 上，样式不能加 scoped -->
<style>
.form-drawer .el-drawer__header {
  margin-bottom: 0;
  padding: 16px 20px;
  border-bottom: 1px solid var(--c-line);
  color: var(--c-ink-1);
}

.form-drawer .el-drawer__body {
  padding: 20px;
  overflow-y: auto;
}

.form-drawer .el-drawer__footer {
  padding: 12px 20px;
  border-top: 1px solid var(--c-line);
  background: var(--c-card);
}

.form-drawer__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  width: 100%;
}

.form-drawer__title {
  font-size: 16px;
  font-weight: 600;
}

.form-drawer__extra {
  display: flex;
  align-items: center;
  gap: 8px;
}

.form-drawer__footer {
  display: flex;
  justify-content: flex-end;
  gap: 10px;
}
</style>
