<template>
  <!-- 标签页 / 频道页共用的聚合布局：标题 + 排序 + 内容网格 + 加载更多 -->
  <div class="collection">
    <header class="collection-head">
      <p class="travel-eyebrow m-0">{{ eyebrow }}</p>
      <h1 class="collection-title">{{ title }}</h1>
      <p v-if="subtitle" class="collection-sub">{{ subtitle }}</p>
    </header>

    <div class="collection-toolbar">
      <el-radio-group v-model="sortModel" size="small">
        <el-radio-button value="latest">{{ $t('collection.sortLatest') }}</el-radio-button>
        <el-radio-button value="hot">{{ $t('collection.sortHot') }}</el-radio-button>
      </el-radio-group>
      <NuxtLink :to="localePath('/')" class="collection-back">{{ $t('collection.back') }}</NuxtLink>
    </div>

    <el-alert
      v-if="error"
      class="mt-4"
      type="error"
      :title="$t('collection.loadFailed')"
      :closable="false"
      show-icon
    />

    <template v-else-if="notes.length">
      <note-grid :notes="notes" class="mt-4" />
      <div class="collection-more">
        <el-button v-if="hasMore" text :loading="pending" @click="emit('load-more')">
          {{ $t('common.loadMore') }}
        </el-button>
        <span v-else class="collection-end">{{ $t('home.end') }}</span>
      </div>
    </template>

    <div v-else-if="pending" class="collection-loading">
      <el-skeleton v-for="i in 6" :key="i" animated>
        <template #template>
          <el-skeleton-item variant="image" class="!h-160px !w-full !rounded-8px" />
          <div class="mt-3 space-y-2">
            <el-skeleton-item variant="text" class="!w-90%" />
            <el-skeleton-item variant="text" class="!w-60%" />
          </div>
        </template>
      </el-skeleton>
    </div>

    <div v-else class="py-80px">
      <el-empty :description="emptyText" />
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import type { CollectionSort } from '~/composables/useCollectionFeed'
import type { Note } from '~/composables/useNotes'
const props = defineProps<{
  eyebrow: string
  title: string
  subtitle?: string
  emptyText: string
  notes: Note[]
  pending: boolean
  error: boolean
  hasMore: boolean
  sort: CollectionSort
}>()

const emit = defineEmits<{
  'load-more': []
  'update:sort': [value: CollectionSort]
}>()

const localePath = useLocalePath()

const sortModel = computed({
  get: () => props.sort,
  set: (value: CollectionSort) => emit('update:sort', value)
})
</script>

<style scoped>
.collection-head {
  margin-bottom: 14px;
}

.collection-title {
  margin: 6px 0 4px;
  color: var(--c-ink-1);
  font-size: 24px;
  font-weight: 600;
  line-height: 1.35;
}

.collection-sub {
  margin: 0;
  color: var(--c-ink-3);
  font-size: 13px;
}

.collection-toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding-bottom: 10px;
  border-bottom: 1px solid var(--c-line);
}

.collection-back {
  color: var(--c-ink-3);
  font-size: 13px;
  text-decoration: none;
}

.collection-back:hover {
  color: var(--el-color-primary);
}

.collection-loading {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px;
  margin-top: 16px;
}

.collection-more {
  display: flex;
  justify-content: center;
  padding: 14px 0 4px;
}

.collection-end {
  color: var(--c-ink-3);
  font-size: 13px;
}

@media (min-width: 768px) {
  .collection-loading {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  .collection-loading {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}
</style>
