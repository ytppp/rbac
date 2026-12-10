<template>
  <note-collection
    v-model:sort="sort"
    :eyebrow="$t('channelPage.eyebrow')"
    :title="channelName"
    :subtitle="$t('collection.count', { count: meta?.total ?? 0 })"
    :empty-text="$t('channelPage.empty')"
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
// 频道名与首页 / 详情页展示一致，直接作为路径参数，便于分享与 SEO
const channelName = computed(() => String(route.params.name ?? '').trim())
const sort = ref<CollectionSort>('latest')

const { notes, meta, pending, error, hasMore, loadMore } = await useCollectionFeed({ channel: channelName, sort })

useHead(() => ({
  title: `${t('channelPage.title', { name: channelName.value })} · ${t('brand.name')}`,
  meta: [{ name: 'description', content: t('channelPage.title', { name: channelName.value }) }]
}))
</script>
