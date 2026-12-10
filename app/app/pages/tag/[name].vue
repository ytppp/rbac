<template>
  <note-collection
    v-model:sort="sort"
    :eyebrow="$t('tagPage.eyebrow')"
    :title="`#${tagName}`"
    :subtitle="$t('collection.count', { count: meta?.total ?? 0 })"
    :empty-text="$t('tagPage.empty')"
    :notes="notes"
    :pending="pending"
    :error="error"
    :has-more="hasMore"
    @load-more="loadMore"
  />
</template>

<script setup lang="ts">
import type { CollectionSort } from '~/composables/useCollectionFeed'

const route = useRoute()
const { t } = useI18n()

// 标签名直接放在路径里，便于分享与 SEO；改名 / 切换标签时靠 computed 触发重新拉取
const tagName = computed(() => String(route.params.name ?? '').trim())
const sort = ref<CollectionSort>('latest')

const { notes, meta, pending, error, hasMore, loadMore } = await useCollectionFeed({ tag: tagName, sort })

useHead(() => ({
  title: `${t('tagPage.title', { name: tagName.value })} · ${t('brand.name')}`,
  meta: [{ name: 'description', content: t('search.taggedWith', { tag: tagName.value }) }]
}))
</script>
