<template>
  <el-popover v-model:visible="visible" placement="bottom-start" :width="380" trigger="click">
    <template #reference>
      <div class="icon-trigger">
        <span class="icon-current">{{ model || '👀' }}</span>
        <span class="icon-text">{{ model ? '更换图标' : '选择图标' }}</span>
        <el-icon class="icon-arrow"><ArrowDown /></el-icon>
      </div>
    </template>

    <div class="icon-picker">
      <el-input
        v-model="keyword"
        size="small"
        placeholder="搜索图标分类，如 美食、旅行"
        clearable
      />

      <el-scrollbar height="250px" class="icon-scroll">
        <div v-for="group in filteredGroups" :key="group.label" class="icon-group">
          <p class="group-title">{{ group.label }}</p>
          <div class="icon-grid">
            <button
              v-for="item in group.icons"
              :key="item"
              type="button"
              class="icon-option"
              :class="{ 'is-active': model === item }"
              :title="group.label"
              @click="selectIcon(item)"
            >
              {{ item }}
            </button>
          </div>
        </div>
        <el-empty v-if="!filteredGroups.length" description="没有匹配的图标" :image-size="50" />
      </el-scrollbar>

      <div class="icon-footer">
        <el-input
          v-model="customIcon"
          size="small"
          maxlength="20"
          placeholder="也可以输入自定义 emoji"
          @keyup.enter="applyCustom"
        />
        <el-button size="small" @click="applyCustom">使用</el-button>
        <el-button size="small" text @click="clearIcon">清除</el-button>
      </div>
    </div>
  </el-popover>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { ArrowDown } from '@element-plus/icons-vue'

const model = defineModel<string>({ default: '' })

const visible = ref(false)
const keyword = ref('')
const customIcon = ref('')

// 按分类列举常用 emoji，app 频道导航直接把它当文本渲染，无需额外图标依赖
const GROUPS = [
  { label: '热门', icons: [ '🔥', '⭐', '❤️', '🌈', '🍀', '🎁', '💡', '📌', '🔔', '💬' ] },
  { label: '穿搭', icons: [ '👗', '👚', '👖', '🧥', '👠', '👟', '👜', '🧣', '🕶️', '💍', '🎩', '🧢' ] },
  { label: '美食', icons: [ '🍜', '🍣', '🍰', '🍞', '🍕', '🍔', '🍩', '🍦', '🥗', '☕', '🍹', '🥘' ] },
  { label: '旅行', icons: [ '✈️', '🏔️', '🏖️', '🗺️', '🧳', '🏕️', '🚗', '⛺', '🌅', '🏯', '🚂', '🗽' ] },
  { label: '生活', icons: [ '🏠', '🪴', '🕯️', '📚', '🎮', '🎬', '🎧', '🧸', '🛋️', '🌙', '🧹', '🧺' ] },
  { label: '运动', icons: [ '⚽', '🏀', '🎾', '🏃', '🧘', '🚴', '🏊', '⛷️', '🏋️', '🥊', '🏸', '🎿' ] },
  { label: '兴趣', icons: [ '🎨', '📷', '🎸', '🎹', '🎤', '✂️', '🧶', '🎯', '♟️', '🎲', '🪁', '🧩' ] },
  { label: '动物', icons: [ '🐶', '🐱', '🐼', '🦊', '🐰', '🐻', '🦁', '🐳', '🐝', '🦋', '🐨', '🐯' ] },
  { label: '其他', icons: [ '🌿', '🌸', '🍁', '❄️', '☀️', '🌊', '🏮', '🎈', '🪄', '🔮', '📦', '🧭' ] }
]

const filteredGroups = computed(() => {
  const query = keyword.value.trim()
  if (!query) return GROUPS

  return GROUPS.filter((group) => group.label.includes(query) || group.icons.some((icon) => icon.includes(query)))
})

function selectIcon(icon: string) {
  model.value = icon
  visible.value = false
  keyword.value = ''
}

function applyCustom() {
  const icon = customIcon.value.trim()
  if (!icon) return

  model.value = icon
  customIcon.value = ''
  visible.value = false
}

function clearIcon() {
  model.value = ''
  visible.value = false
}
</script>

<style scoped>
.icon-trigger {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  min-width: 180px;
  height: 32px;
  padding: 0 10px;
  border: 1px solid var(--el-border-color);
  border-radius: 6px;
  background: var(--el-fill-color-blank);
  cursor: pointer;
  transition: border-color 0.2s ease;
}

.icon-trigger:hover {
  border-color: var(--el-color-primary);
}

.icon-current {
  font-size: 20px;
  line-height: 1;
}

.icon-text {
  flex: 1;
  color: var(--el-text-color-secondary);
  font-size: 13px;
  text-align: left;
}

.icon-arrow {
  color: var(--el-text-color-placeholder);
  font-size: 12px;
}

.icon-picker {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.icon-scroll {
  margin: 0 -4px;
  padding: 0 4px;
}

.icon-group + .icon-group {
  margin-top: 10px;
}

.group-title {
  margin: 0 0 6px;
  color: var(--el-text-color-secondary);
  font-size: 12px;
}

.icon-grid {
  display: grid;
  grid-template-columns: repeat(8, minmax(0, 1fr));
  gap: 4px;
}

.icon-option {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  aspect-ratio: 1;
  padding: 0;
  border: 1px solid transparent;
  border-radius: 8px;
  background: transparent;
  font-size: 20px;
  line-height: 1;
  cursor: pointer;
  transition: background-color 0.15s ease, border-color 0.15s ease;
}

.icon-option:hover {
  background: var(--el-fill-color-light);
  border-color: var(--el-border-color-lighter);
}

.icon-option.is-active {
  background: var(--el-color-primary-light-9);
  border-color: var(--el-color-primary);
}

.icon-footer {
  display: flex;
  align-items: center;
  gap: 8px;
  padding-top: 8px;
  border-top: 1px solid var(--el-border-color-lighter);
}
</style>
